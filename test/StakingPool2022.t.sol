// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {StakingPool2022} from "../src/fixtures/StakingPool2022.sol";

interface StakingVm {
    function deal(address, uint256) external;
    function prank(address) external;
    function expectRevert(bytes4) external;
}

contract StakingPool2022Test {
    StakingVm private constant vm = StakingVm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address private constant ALICE = address(0xA11CE);
    address private constant BOB = address(0xB0B);
    StakingPool2022 private pool;

    function setUp() public {
        vm.deal(address(this), 100 ether);
        vm.deal(ALICE, 100 ether);
        vm.deal(BOB, 100 ether);
        pool = new StakingPool2022();
    }

    function depositAs(address who, uint256 amount) internal returns (uint256) {
        vm.prank(who);
        return pool.deposit{value: amount}(1);
    }

    function checkAccounting() internal view {
        require(pool.assets() <= address(pool).balance, "insolvent");
        require(pool.supply() == pool.shares(ALICE) + pool.shares(BOB), "share conservation");
    }

    function testRewardsRequireRealFunding() public {
        depositAs(ALICE, 2 ether);
        pool.fundRewards{value: 1 ether}();
        require(pool.assets() == 3 ether, "incorrect assets");
        require(pool.supply() == 2 ether, "unexpected issuance");
        checkAccounting();
    }

    function testRewardsWithoutSharesRejected() public {
        vm.expectRevert(StakingPool2022.InvalidAmount.selector);
        pool.fundRewards{value: 1 ether}();
    }

    function testUnauthorizedPauseRejected() public {
        vm.expectRevert(StakingPool2022.Unauthorized.selector);
        vm.prank(BOB);
        pool.setDepositsPaused(true);
        require(!pool.depositsPaused(), "pause changed");
    }

    function testUnauthorizedRewardFundingRejected() public {
        depositAs(ALICE, 1 ether);
        vm.expectRevert(StakingPool2022.Unauthorized.selector);
        vm.prank(BOB);
        pool.fundRewards{value: 1 ether}();
        checkAccounting();
    }

    function testDepositPausePreservesRedemption() public {
        depositAs(ALICE, 2 ether);
        pool.setDepositsPaused(true);
        vm.expectRevert(StakingPool2022.Paused.selector);
        vm.prank(BOB);
        pool.deposit{value: 1 ether}(1);
        vm.prank(ALICE);
        pool.redeem(2 ether, 2 ether);
        require(pool.assets() == 0 && pool.supply() == 0, "exit failed");
    }

    function testDepositSlippageProtection() public {
        depositAs(ALICE, 2 ether);
        pool.fundRewards{value: 2 ether}();
        vm.expectRevert(StakingPool2022.Slippage.selector);
        vm.prank(BOB);
        pool.deposit{value: 2 ether}(2 ether);
        checkAccounting();
    }

    function testRedemptionSlippageProtection() public {
        depositAs(ALICE, 2 ether);
        vm.expectRevert(StakingPool2022.Slippage.selector);
        vm.prank(ALICE);
        pool.redeem(1 ether, 2 ether);
        checkAccounting();
    }

    function testCannotRedeemUnownedShares() public {
        depositAs(ALICE, 2 ether);
        vm.expectRevert(StakingPool2022.InvalidAmount.selector);
        vm.prank(BOB);
        pool.redeem(1 ether, 0);
        checkAccounting();
    }

    function testRewardDistributionAndCompleteExit() public {
        depositAs(ALICE, 2 ether);
        depositAs(BOB, 2 ether);
        pool.fundRewards{value: 2 ether}();
        vm.prank(ALICE);
        require(pool.redeem(2 ether, 3 ether) == 3 ether, "Alice payout");
        vm.prank(BOB);
        require(pool.redeem(2 ether, 3 ether) == 3 ether, "Bob payout");
        require(pool.assets() == 0 && pool.supply() == 0, "residual accounting");
        checkAccounting();
    }

    function testFuzzSolvencyAndShareConservation(uint96 a, uint96 b, uint96 r) public {
        uint256 first = uint256(a) % (10 ether) + 1;
        uint256 second = uint256(b) % (10 ether) + 1;
        uint256 reward = uint256(r) % (10 ether) + 1;
        depositAs(ALICE, first);
        depositAs(BOB, second);
        pool.fundRewards{value: reward}();
        checkAccounting();
        vm.prank(ALICE);
        pool.redeem(first, first);
        checkAccounting();
        vm.prank(BOB);
        pool.redeem(second, second);
        checkAccounting();
        require(pool.assets() == 0 && pool.supply() == 0, "incomplete exit");
    }
}

// Local fixture receiver: checks that the pool rejects nested entry and that
// failed payouts roll back accounting. No external protocol calls.
contract StakingCallbackReceiver {
    StakingPool2022 private immutable pool;
    bool public rejectedNestedEntry;
    bool public rejectPayment;

    constructor(StakingPool2022 target) { pool = target; }

    function stake() external payable { pool.deposit{value: msg.value}(1); }

    function exit(uint256 amount) external { pool.redeem(amount, amount); }

    function setRejectPayment(bool value) external { rejectPayment = value; }

    receive() external payable {
        if (rejectPayment) revert("receiver rejected payment");
        try pool.redeem(1, 0) returns (uint256) {
            revert("nested entry unexpectedly accepted");
        } catch (bytes memory reason) {
            require(bytes4(reason) == StakingPool2022.Reentered.selector, "wrong guard");
            rejectedNestedEntry = true;
        }
    }
}

contract StakingCallbackTest {
    StakingVm private constant vm = StakingVm(address(uint160(uint256(keccak256("hevm cheat code")))));
    StakingPool2022 private pool;
    StakingCallbackReceiver private receiver;

    function setUp() public {
        vm.deal(address(this), 10 ether);
        pool = new StakingPool2022();
        receiver = new StakingCallbackReceiver(pool);
        receiver.stake{value: 2 ether}();
    }

    function testNestedRedemptionRejected() public {
        receiver.exit(1 ether);
        require(receiver.rejectedNestedEntry(), "callback not checked");
        require(address(receiver).balance == 1 ether, "unexpected payment");
        require(pool.assets() == 1 ether, "asset accounting");
        require(pool.supply() == 1 ether, "share accounting");
        require(pool.shares(address(receiver)) == 1 ether, "receiver shares");
        require(address(pool).balance == pool.assets(), "balance mismatch");
    }

    function testFailedPayoutRollsBackAccountingAndAllowsRetry() public {
        receiver.setRejectPayment(true);
        vm.expectRevert(StakingPool2022.TransferFailed.selector);
        receiver.exit(1 ether);
        require(pool.assets() == 2 ether && pool.supply() == 2 ether, "state changed");
        require(pool.shares(address(receiver)) == 2 ether, "shares changed");
        require(address(pool).balance == 2 ether, "balance changed");
        receiver.setRejectPayment(false);
        receiver.exit(2 ether);
        require(pool.assets() == 0 && pool.supply() == 0, "retry failed");
        require(address(receiver).balance == 2 ether, "incorrect payout");
    }
}
