// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

contract MockCreditStrategy {
    address public manager;
    bool    public whitelistEnabled = false;

    mapping(address => bool) public whitelistedAddresses;
    mapping(address => bool) private _operators;

    constructor(address _manager) {
        manager = _manager;
        _operators[_manager] = true;
    }

    function isOperator(address account) external view returns (bool) {
        return _operators[account];
    }

    function addOperator(address account) external {
        _operators[account] = true;
    }

    function totalActiveCredit() external pure returns (uint256) {
        return 0;
    }

    function accrueFees() external {}

    function setLastManagementFeeTimestamp() external {}

    function deposit(uint256) external {}

    function withdraw(uint256) external {}
}
