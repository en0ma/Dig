// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

// Synthetic fixture only; not a production contract or mainnet target.
interface Vm {
    function deal(address account, uint256 balance) external;
}

contract LocalVault {
    address public immutable owner;
    uint256 public accounted;

    constructor() { owner = msg.sender; }

    function deposit() external payable { accounted += msg.value; }

    function withdraw(uint256 amount) external {
        require(msg.sender == owner, "not owner");
        require(amount <= accounted, "insufficient");
        accounted -= amount;
        (bool ok,) = payable(owner).call{value: amount}("");
        require(ok, "transfer failed");
    }
}

contract UnprivilegedCaller {
    function tryWithdraw(LocalVault vault, uint256 amount) external returns (bool) {
        (bool ok,) = address(vault).call(abi.encodeCall(vault.withdraw, (amount)));
        return ok;
    }
}

contract LocalVaultTest {
    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    LocalVault private vault;

    receive() external payable {}

    function setUp() public {
        vm.deal(address(this), 10 ether);
        vault = new LocalVault();
        vault.deposit{value: 1 ether}();
    }

    function testAuthorizedWithdrawal() public {
        vault.withdraw(0.25 ether);
        require(vault.accounted() == 0.75 ether, "accounting");
        require(address(vault).balance == 0.75 ether, "balance");
    }

    function testUnauthorizedWithdrawalRejected() public {
        UnprivilegedCaller caller = new UnprivilegedCaller();
        require(!caller.tryWithdraw(vault, 1 ether), "authorization");
        require(vault.accounted() == 1 ether, "accounting changed");
        require(address(vault).balance == 1 ether, "balance changed");
    }

    function testFuzzWithdrawalConservesBalance(uint96 rawAmount) public {
        uint256 amount = uint256(rawAmount) % (1 ether + 1);
        vault.withdraw(amount);
        require(address(vault).balance == 1 ether - amount, "balance");
        require(vault.accounted() == address(vault).balance, "accounting");
    }
}
