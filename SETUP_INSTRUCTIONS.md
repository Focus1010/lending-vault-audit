# Foundry Setup Instructions

## Installation Steps

### Step 1 — Install Foundry

```bash
curl -L https://foundry.paradigm.xyz | bash
```

Then run:
```bash
foundryup
```

Verify installation:
```bash
forge --version
```

---

## Project Structure

The repository is already initialized with the following structure:

```
lending-vault-audit/
├── src/
│   ├── LendingVault.sol (vulnerable contract)
│   └── mocks/
│       ├── MockERC20.sol
│       ├── MockLiquidStrategy.sol
│       └── MockCreditStrategy.sol
├── test/
│   └── L01_RecoverTokens.t.sol (PoC test)
├── lib/
│   ├── openzeppelin-contracts/
│   └── forge-std/
├── foundry.toml (configuration)
└── SETUP_INSTRUCTIONS.md (this file)
```

---

## Install Dependencies

Dependencies are configured in `foundry.toml` with remappings already set up.

To ensure everything is installed, run:
```bash
forge install OpenZeppelin/openzeppelin-contracts
forge install foundry-rs/forge-std
```

---

## Run the PoC Test

Execute the vulnerability PoC:

```bash
forge test --match-test testL01_ManagerDrainsVaultViaRecoverTokens -vvv
```

### Expected Output

```
============ BEFORE ATTACK ============
Vault USDC balance:      20000000000
Attacker USDC balance:   0
Alice shares:            10000000000
Bob shares:              10000000000
Total vault assets:      20000000000

============ AFTER ATTACK ============
Vault USDC balance:      0
Attacker USDC balance:   20000000000
Alice shares:            10000000000
Bob shares:              10000000000
Total vault assets:      0

============ IMPACT ============
Alice lost USDC:         10000000000
Bob lost USDC:           10000000000
Total drained:           20000000000
Fix: require(token != underlyingAsset)

[PASS] testL01_ManagerDrainsVaultViaRecoverTokens()
```

---

## Save Output to File

```bash
forge test --match-test testL01_ManagerDrainsVaultViaRecoverTokens -vvv > poc_output.txt
```

---

## Vulnerability Summary (L-01)

**Issue:** Unrestricted Token Recovery  
**Location:** `LendingVault.recoverTokens()`  
**Severity:** Critical  

### Problem
The `recoverTokens()` function allows the vault manager to transfer ANY ERC20 token from the vault without restrictions. This includes the underlying asset itself.

### Attack Path
1. Users deposit USDC into the vault
2. Manager calls `recoverTokens(USDC, attacker, fullBalance)`
3. All vault funds are transferred to an arbitrary address
4. User shares become worthless

### Fix
Add a single line to prevent recovery of the underlying asset:

```solidity
function recoverTokens(address token, address to, uint256 amount) external {
    _onlyVaultManager();
    require(token != underlyingAsset, "Cannot recover underlying asset");
    IERC20(token).safeTransfer(to, amount);
    emit TokensRecovered(msg.sender, to, token, amount);
}
```

---

## Useful Commands

| Command | Purpose |
|---------|----------|
| `forge test` | Run all tests |
| `forge test -vvv` | Run all tests with verbose output |
| `forge test --match-test testName` | Run specific test |
| `forge build` | Compile contracts |
| `forge clean` | Remove build artifacts |
| `forge gas-report` | Generate gas usage report |

---

## Next Steps

1. ✅ Install Foundry
2. ✅ Clone/set up repository
3. ✅ Install dependencies (`forge install`)
4. ✅ Run the PoC test
5. ✅ Review the vulnerability in `src/LendingVault.sol`
6. ✅ Apply the fix and verify test passes

---

For more information on Foundry, visit: https://book.getfoundry.sh/
