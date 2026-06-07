// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.25;

import {Math} from "openzeppelin/utils/math/Math.sol";
import {SafeERC20} from "openzeppelin/token/ERC20/utils/SafeERC20.sol";
import {ERC20} from "openzeppelin/token/ERC20/ERC20.sol";
import {ERC4626} from "openzeppelin/token/ERC20/extensions/ERC4626.sol";
import {IERC20} from "openzeppelin/token/ERC20/IERC20.sol";
import {ReentrancyGuard} from "openzeppelin/utils/ReentrancyGuard.sol";
import {Pausable} from "openzeppelin/utils/Pausable.sol";
import {AccessControl} from "openzeppelin/access/AccessControl.sol";

interface ICreditStrategy {
    function manager() external view returns (address);
    function isOperator(address) external view returns (bool);
    function whitelistEnabled() external view returns (bool);
    function whitelistedAddresses(address) external view returns (bool);
    function totalActiveCredit() external view returns (uint256);
    function accrueFees() external;
    function setLastManagementFeeTimestamp() external;
    function deposit(uint256) external;
    function withdraw(uint256) external;
}

interface ILiquidStrategy {
    function asset() external view returns (address);
    function totalAssets() external view returns (uint256);
    function deposit(uint256) external;
    function withdraw(uint256) external;
}

contract LendingVault is ERC4626, Pausable, AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;
    using Math for uint256;

    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    address public immutable underlyingAsset;
    address public creditStrategy;
    ILiquidStrategy public liquidStrategy;
    uint256 public immutable baseUnit;

    uint256 public totalPendingDeposits;
    uint256 public totalClaimableRedeemAssets;
    uint256 constant REQUEST_ID = 0;

    mapping(uint256 => mapping(address => uint256)) public pendingDepositRequest;
    mapping(uint256 => mapping(address => uint256)) public claimableDepositRequest;
    mapping(uint256 => mapping(address => uint256)) public claimableDepositRequestShares;
    mapping(uint256 => mapping(address => uint256)) public pendingRedeemRequest;
    mapping(uint256 => mapping(address => uint256)) public claimableRedeemRequest;
    mapping(uint256 => mapping(address => uint256)) public claimableRedeemRequestAssets;
    mapping(address => mapping(address => bool)) public isOperator;

    event TokensRecovered(address indexed manager, address indexed to, address token, uint256 amount);
    event LiquidStrategySet(address strategy);
    event CreditStrategySet(address strategy);

    error CannotBeZeroAddress();
    error OnlyVaultManager();
    error OnlyCreditStrategy();
    error InsufficientAvailableAssets();
    error OnlyNativeAsset();

    constructor(
        address asset_,
        string memory name_,
        string memory symbol_,
        address liquidStrategy_,
        address creditStrategy_
    ) ERC4626(IERC20(asset_)) ERC20(name_, symbol_) {
        if (
            asset_          == address(0) ||
            liquidStrategy_ == address(0) ||
            creditStrategy_ == address(0)
        ) revert CannotBeZeroAddress();

        underlyingAsset  = asset_;
        baseUnit         = 10 ** decimals();
        liquidStrategy   = ILiquidStrategy(liquidStrategy_);
        creditStrategy   = creditStrategy_;

        address mgr = ICreditStrategy(creditStrategy_).manager();
        _grantRole(DEFAULT_ADMIN_ROLE, mgr);
        _grantRole(PAUSER_ROLE, mgr);
    }

    function _onlyVaultManager() internal view {
        if (msg.sender != ICreditStrategy(creditStrategy).manager())
            revert OnlyVaultManager();
    }

    function _onlyCreditStrategy() internal view {
        if (msg.sender != creditStrategy)
            revert OnlyCreditStrategy();
    }

    function totalAssets() public view override returns (uint256) {
        return totalLiquidAssets()
            + ICreditStrategy(creditStrategy).totalActiveCredit();
    }

    function totalLiquidAssets() public view returns (uint256) {
        uint256 liquid = address(liquidStrategy) == address(0)
            ? 0
            : liquidStrategy.totalAssets();
        return IERC20(underlyingAsset).balanceOf(address(this))
            - totalPendingDeposits
            - totalClaimableRedeemAssets
            + liquid
            + IERC20(underlyingAsset).balanceOf(creditStrategy);
    }

    function deposit(uint256 assets, address receiver)
        public
        override
        nonReentrant
        whenNotPaused
        returns (uint256 shares)
    {
        shares = previewDeposit(assets);
        IERC20(underlyingAsset).safeTransferFrom(msg.sender, address(this), assets);
        _mint(receiver, shares);
    }

    function recoverTokens(address token, address to, uint256 amount) external {
        _onlyVaultManager();
        IERC20(token).safeTransfer(to, amount);
        emit TokensRecovered(msg.sender, to, token, amount);
    }

    function mintFeeShares(address receiver, uint256 shares) external {
        _onlyCreditStrategy();
        _mint(receiver, shares);
    }

    function pause() external {
        if (!hasRole(PAUSER_ROLE, msg.sender)) revert();
        _pause();
    }

    function unpause() external {
        if (!hasRole(PAUSER_ROLE, msg.sender)) revert();
        _unpause();
    }
}
