// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

contract CbdcCompliance {
    address public centralBank;
    address public cbdc;

    mapping(address => bool) public frozenAccount;
    mapping(address => bool) public blacklisted;
    mapping(address => bool) public isCommercialBank;

    event AccountFrozen(address indexed account);
    event AccountUnfrozen(address indexed account);
    event AccountBlacklisted(address indexed account);
    event AccountUnblacklisted(address indexed account);

    error Unauthorized();
    error InvalidAddress();

    modifier onlyCentralBank() {
        if (msg.sender != centralBank) {
            revert Unauthorized();
        }
        _;
    }

    modifier onlyCentralBankOrToken() {
        if (msg.sender != centralBank && msg.sender != cbdc) revert Unauthorized();
        _;
    }

    modifier accountNotFrozen(address _account) {
        if (frozenAccount[_account]) {
            revert Unauthorized();
        }
        _;
    }

    modifier notBlacklisted(address _account) {
        if (blacklisted[_account]) {
            revert Unauthorized();
        }
        _;
    }

    modifier validAddress(address _addr) {
        if (_addr == address(0)) {
            revert InvalidAddress();
        }
        _;
    }

    constructor(address _centralBank) {
        centralBank = _centralBank;
    }

    function registerCommercialBank(address _bank) external onlyCentralBankOrToken validAddress(_bank) {
        isCommercialBank[_bank] = true;
    }

    function removeCommercialBank(address _bank) external onlyCentralBankOrToken validAddress(_bank) {
        isCommercialBank[_bank] = false;
    }

    function freezeAccount(address _account) external onlyCentralBank validAddress(_account) {
        frozenAccount[_account] = true;
        emit AccountFrozen(_account);
    }

    function unfreezeAccount(address _account) external onlyCentralBank validAddress(_account) {
        frozenAccount[_account] = false;
        emit AccountUnfrozen(_account);
    }

    function blacklistAccount(address _account) external onlyCentralBank validAddress(_account) {
        blacklisted[_account] = true;
        emit AccountBlacklisted(_account);
    }

    function unblacklistAccount(address _account) external onlyCentralBank validAddress(_account) {
        blacklisted[_account] = false;
        emit AccountUnblacklisted(_account);
    }

    function checkCompliance(address _from, address _to)
        external
        view
        accountNotFrozen(_from)
        accountNotFrozen(_to)
        notBlacklisted(_from)
        notBlacklisted(_to)
        returns (bool)
    {
        return true;
    }

    function setToken(address _token) external onlyCentralBank validAddress(_token) {
        cbdc = _token;
    }
}
