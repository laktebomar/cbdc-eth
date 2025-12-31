// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;
import "./CbdcCompliance.sol";

/*
    Digital Moroccan dirham (EMAD) CBDC Token Contract
    @author Neotrix Solutions
    @notice This contract implements a CBDC token with compliance features.
    @dev The contract includes mechanisms for daily transfer limits, user limits, and commercial bank management.
    @title CbdcToken
    @version 1.0
*/
contract CbdcToken {
    string public name = "Digital Moroccan dirham";
    string public symbol = "EMAD";
    uint8 public decimals = 18;
    CbdcCompliance public immutable compliance;
    uint256 public totalSupply;
    uint256 public constant MAX_USER_LIMIT = 1000 * (10 ** 18);
    uint256 public constant COMMERCIAL_BANK_ALLOCATION = 1_000_000 * (10 ** 18);
    uint256 public constant DAILY_TRANSFER_LIMIT = 100_000 * (10 ** 18);
    uint256 public constant CENTRAL_BANK_ALLOCATION = 9_000_000 * (10 ** 18);
    uint256 public constant DEFAULT_USER_LIMIT = 50_000 * (10 ** 18);
    address public centralBank;
    mapping(address => uint256) public dailyTransferred;
    mapping(address => uint256) public lastTransferReset;
    mapping(address => uint256) public  balanceOf;
    mapping(address => uint256) private  userLimits;
    mapping(address => mapping(address => bool)) public bankCustody;
    
    event Transfer(address indexed from, address indexed to, uint256 value);
    event CommercialBankAdded(address indexed bank);
    event UserLimitSet(address indexed user, uint256 limit);
    event CommercialBankRemoved(address indexed bank);
    event Mint (address indexed to, uint256 value);
    event Burn (address indexed from, uint256 value);
    event CustodyAuthorized(address indexed user, address indexed bank);
    event CustodyRevoked(address indexed user, address indexed bank);
    error InvalidAddress();
    error ExceedsDailyLimit();
    error Unauthorized();
    error ExceedsUserLimit();
    error InsufficientBalance();
    /**
        @notice Constructor to initialize the CBDC token contract.
        @param _centralBank The address of the central bank.
        @param _complianceContract The address of the compliance contract.
        @param _commercialBanks An array of initial commercial bank addresses.
        @dev Initializes the total supply and allocates tokens to the central bank and commercial banks, for testing purposes the compliance contract should be deployed first, check the deployment script.
    */ 
    constructor(address _centralBank, address _complianceContract ,address[] memory _commercialBanks) {
        if (_centralBank == address(0)) revert InvalidAddress();
        if (_complianceContract == address(0)) revert InvalidAddress();  
        centralBank = _centralBank;
        compliance = CbdcCompliance(_complianceContract);
        totalSupply = CENTRAL_BANK_ALLOCATION + (_commercialBanks.length * COMMERCIAL_BANK_ALLOCATION);
        balanceOf[centralBank] = CENTRAL_BANK_ALLOCATION;

        for (uint256 i = 0; i < _commercialBanks.length; i++) {
            address bank = _commercialBanks[i];
            if (bank == address(0)) revert InvalidAddress();
            balanceOf[bank] = COMMERCIAL_BANK_ALLOCATION;
            
            emit CommercialBankAdded(bank);
        }
    }
    /***
        @notice Modifier to restrict access to only the central bank.
    */
    modifier onlyCentralBank(){
            if (msg.sender != centralBank) {
                revert Unauthorized();
            }
            _;
        }
    modifier onlyCommercialBank(){
            if (!compliance.isCommercialBank(msg.sender)) {
                revert Unauthorized();
            }
            _;
        }
    /**
        @notice Internal function to handle token transfers with compliance checks.
        @param _from The address of the sender.
        @param _to The address of the recipient.
        @param _value The amount of tokens to transfer.
    */

    function _transfer(address _from, address _to, uint256 _value) internal  {
        if (_to == address(0)) revert InvalidAddress();
        compliance.checkCompliance(_from, _to);
        uint256 bal = balanceOf[_from];
        if (bal < _value) revert InsufficientBalance();

        if (!compliance.isCommercialBank(_from) && _from != centralBank) {
            _checkDailyLimit(_from, _value);
        }

        if (!compliance.isCommercialBank(_to) && _to != centralBank) {
            uint256 limit = userLimits[_to];
            if (limit == 0) limit = DEFAULT_USER_LIMIT;
            
            if (balanceOf[_to] + _value > limit) {
                revert ExceedsUserLimit();
            }
        }
        
        unchecked {
            balanceOf[_from] = bal - _value;  
            balanceOf[_to] += _value;         
            }
        emit Transfer(_from, _to, _value);
    }
    /**
        @notice Public function to transfer tokens.
        @param _to The address of the recipient.
        @param _value The amount of tokens to transfer.
    */

    function transfer(address _to, uint256 _value) external 
            {
        _transfer(msg.sender, _to, _value);
    }   
    /**
        @notice Function for commercial banks to transfer tokens on behalf of users under custody.
        @param _from The address of the sender.
        @param _to The address of the recipient.
        @param _value The amount of tokens to transfer.
    */

    function bankTransfer(address _from, address _to, uint256 _value) external  onlyCommercialBank()
                {
        if (!bankCustody[_from][msg.sender]) {
            revert Unauthorized();
        }
        _transfer(_from, _to, _value);
    }

    /**
        @notice Function for commercial banks to authorize custody of user accounts.
        @param _bank The address of the bank to authorize.
    */

    function authorizeCustody(address _bank) external
            {
        if (!compliance.isCommercialBank(_bank)) revert Unauthorized();
        bankCustody[msg.sender][_bank] = true;
        emit CustodyAuthorized(msg.sender, _bank);
    }
    /**
        @notice Function for commercial banks to revoke custody of user accounts.
        @param _bank The address of the bank to revoke.
    */

    function revokeCustody(address _bank) external
            {
        bankCustody[msg.sender][_bank] = false;
        emit CustodyRevoked(msg.sender, _bank);
    }
    /**
        @notice Function for the central bank to mint new tokens.
        @param _to The address of the recipient.
        @param _value The amount of tokens to mint.
    */

    function mint(address _to, uint256 _value) external onlyCentralBank()
        {
        if (_to == address(0)) revert InvalidAddress();
        compliance.checkCompliance(address(0), _to);
        totalSupply += _value;
        balanceOf[_to] += _value;
        emit Mint(_to, _value);
        emit Transfer(address(0), _to, _value);
    }

    /**
        @notice Function for the central bank to burn tokens from a specified address.
        @param _from The address from which tokens will be burned.
        @param _value The amount of tokens to burn.
    */

    function burn(address _from, uint256 _value) external onlyCentralBank()
        {   
        if (_from == address(0)) revert InvalidAddress();
        compliance.checkCompliance(_from,address(0));
        if (balanceOf[_from] < _value) {
            revert InsufficientBalance();
        }
        balanceOf[_from] -= _value;
        totalSupply -= _value;
        emit Burn(_from, _value);
        emit Transfer(_from, address(0), _value);
    }

    /**
        @notice Function for commercial banks to set user limits.
        @param _user The address of the user.
        @param _limit The new limit to set.
    */
   function setUserLimit(address _user, uint256 _limit) external onlyCommercialBank()
        {
        if (_limit > MAX_USER_LIMIT) {
            revert ExceedsUserLimit();
        }
        userLimits[_user] = _limit;
        emit UserLimitSet(_user, _limit);
    }
    /**
        @notice Function for the central bank to add a new commercial bank.
        @param _bank The address of the commercial bank to add.
    */

    function addCommercialBank(address _bank) external onlyCentralBank(){
        if (_bank == address(0)) revert InvalidAddress();
        compliance.registerCommercialBank(_bank);
        balanceOf[_bank] += COMMERCIAL_BANK_ALLOCATION;
        totalSupply += COMMERCIAL_BANK_ALLOCATION;
        emit CommercialBankAdded(_bank);
    }
    /**
        @notice Function for the central bank to remove a commercial bank.
        @param _bank The address of the commercial bank to remove.
    */

    function removeCommercialBank(address _bank) external onlyCentralBank() 
        {
        uint256 bal = balanceOf[_bank] ;
        balanceOf[_bank] = 0;
        balanceOf[centralBank] += bal;
        compliance.removeCommercialBank(_bank);
        emit CommercialBankRemoved(_bank);
    }
    /**
        @notice Internal function to check and update the daily transfer limit for a user.
        @param _user The address of the user.
        @param _value The amount of tokens to transfer.
    */

    function _checkDailyLimit(address _user, uint256 _value) internal {        
        if (block.timestamp >= lastTransferReset[_user] + 1 days) {
            dailyTransferred[_user] = 0;
            lastTransferReset[_user] = block.timestamp;
        }
        if (dailyTransferred[_user] + _value > DAILY_TRANSFER_LIMIT) {
            revert ExceedsDailyLimit();
        }
        
        dailyTransferred[_user] += _value;
    }
    /**
        @notice Function to get the user limit for a specific user or default User limit.
        @param _user The address of the user.
        @return The user limit.
    */

    function getUserLimit(address _user) external view returns (uint256) {
        uint256 limit = userLimits[_user];
        return limit == 0 ? DEFAULT_USER_LIMIT : limit;
    }
    /**
        @notice Function to get the remaining daily transfer limit for a specific user.
        @param _user The address of the user.
        @return The remaining daily transfer limit.
    */

    function getRemainingDailyLimit(address _user) 
        external 
        view 
        returns (uint256) 
    {
        if (block.timestamp >= lastTransferReset[_user] + 1 days) {
            return DAILY_TRANSFER_LIMIT;
        }
        return DAILY_TRANSFER_LIMIT - dailyTransferred[_user];
    }
}