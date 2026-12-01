// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @notice Synthetic teaching fixture. Not Frax code, an ERC4626 implementation,
/// or a deployable production staking system.
contract StakingPool2022 {
    address public immutable admin = msg.sender;
    uint256 public assets;
    uint256 public supply;
    mapping(address => uint256) public shares;
    bool public depositsPaused;
    bool private entered;

    error Unauthorized();
    error InvalidAmount();
    error Paused();
    error Slippage();
    error TransferFailed();
    error Reentered();

    modifier onlyAdmin() {
        if (msg.sender != admin) revert Unauthorized();
        _;
    }

    modifier nonReentrant() {
        if (entered) revert Reentered();
        entered = true;
        _;
        entered = false;
    }

    function setDepositsPaused(bool paused) external onlyAdmin {
        depositsPaused = paused;
    }

    function deposit(uint256 minShares) external payable nonReentrant returns (uint256 minted) {
        if (depositsPaused) revert Paused();
        if (msg.value == 0) revert InvalidAmount();
        minted = supply == 0 ? msg.value : msg.value * supply / assets;
        if (minted == 0 || minted < minShares) revert Slippage();
        shares[msg.sender] += minted;
        supply += minted;
        assets += msg.value;
    }

    // Rewards become accounted only when funded in this transaction.
    function fundRewards() external payable onlyAdmin nonReentrant {
        if (msg.value == 0 || supply == 0) revert InvalidAmount();
        assets += msg.value;
    }

    function redeem(uint256 amount, uint256 minAssets) external nonReentrant returns (uint256 payout) {
        if (amount == 0 || amount > shares[msg.sender]) revert InvalidAmount();
        payout = amount * assets / supply;
        if (payout == 0 || payout < minAssets) revert Slippage();
        shares[msg.sender] -= amount;
        supply -= amount;
        assets -= payout;
        (bool ok,) = payable(msg.sender).call{value: payout}("");
        if (!ok) revert TransferFailed();
    }
}
