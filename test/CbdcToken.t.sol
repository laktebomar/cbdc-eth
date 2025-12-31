// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "../src/CbdcCompliance.sol";
import "../src/CbdcToken.sol";
import "forge-std/Test.sol";

contract CbdcTokenTest is Test {
    CbdcCompliance compliance;
    CbdcToken token;
    address centralBank = address(0x1);
    address commercialBank = address(0x2);
    address user = address(0x3);
    uint256 public constant DEFAULT_USER_LIMIT = 50_000 * (10 ** 18);

    function setUp() public {
        vm.prank(centralBank);
        compliance = new CbdcCompliance(centralBank);

        address[] memory banks = new address[](1);
        banks[0] = commercialBank;

        vm.prank(centralBank);
        token = new CbdcToken(centralBank, address(compliance), banks);
        vm.prank(centralBank);
        compliance.setToken(address(token));
        vm.prank(centralBank);
        compliance.registerCommercialBank(commercialBank);
        vm.prank(commercialBank);
        token.transfer(user, 10_000 * 10 ** 18);
    }

    function testAuthorizeCustody() public {
        vm.prank(user);
        token.authorizeCustody(commercialBank);
        assertTrue(token.bankCustody(user, commercialBank));
    }

    function testRevokeCustody() public {
        vm.prank(user);
        token.authorizeCustody(commercialBank);
        vm.prank(user);
        token.revokeCustody(commercialBank);
        assertFalse(token.bankCustody(user, commercialBank));
    }

    function fuzz_testBankTransfer(uint256 amount) public { 
        vm.assume(amount > 0 && amount <= 10_000 * 10 ** 18);
        vm.prank(user);
        token.authorizeCustody(commercialBank);
        vm.prank(commercialBank);
        token.bankTransfer(user, address(0x4), amount);
        assertEq(token.balanceOf(address(0x4)), amount);
        assertEq(token.balanceOf(user), 10_000 * 10 ** 18 - amount);
    }
   function testTransfer() public {
        vm.prank(user);
        token.transfer(address(0x5), 1_000 * 10 ** 18);
        assertEq(token.balanceOf(address(0x5)), 1_000 * 10 ** 18);
        assertEq(token.balanceOf(user), 9_000 * 10 ** 18);
   }
   function testGetUserBalance() public {
        uint256 balance = token.balanceOf(user);
        assertEq(balance, 10_000 * 10 ** 18);
   }
   function testGetBankBalance() public {
        uint256 balance = token.balanceOf(commercialBank);
        assertEq(balance, token.balanceOf(commercialBank));
   }

   function testGetUserLimit() public {
        uint256 limit = token.getUserLimit(user);
        assertEq(limit, DEFAULT_USER_LIMIT);
   }

   function testMintByCentralBank() public {
        uint256 mintAmount = 20_000 * 10 ** 18;
        uint256 bankBalbefore = token.balanceOf(commercialBank);
        vm.prank(centralBank);
        token.mint(commercialBank, mintAmount);
        assertEq(token.balanceOf(commercialBank), bankBalbefore + mintAmount);
   }
   function testBurnByCentralBank() public {
        uint256 burnAmount = 5_000 * 10 ** 18;
        uint256 bankBalbefore = token.balanceOf(commercialBank);
        vm.prank(centralBank);
        token.burn(commercialBank, burnAmount);
        assertEq(token.balanceOf(commercialBank), bankBalbefore - burnAmount);
   }

   function testFreezeAccount() public {
        vm.prank(centralBank);
        compliance.freezeAccount(user);
        vm.prank(user);
        vm.expectRevert("Unauthorized()");
        token.transfer(address(0x6), 1_000 * 10 ** 18);
   }
   function testUnfreezeAccount() public {
        vm.prank(centralBank);
        compliance.freezeAccount(user);
        vm.prank(centralBank);
        compliance.unfreezeAccount(user);
        vm.prank(user);
        token.transfer(address(0x6), 1_000 * 10 ** 18);
        assertEq(token.balanceOf(address(0x6)), 1_000 * 10 ** 18);
   }
   function testBlacklistAccount() public {
        vm.prank(centralBank);
        compliance.blacklistAccount(user);
        vm.prank(user);
        vm.expectRevert("Unauthorized()");
        token.transfer(address(0x7), 1_000 * 10 ** 18);
   }
    function testUnblacklistAccount() public {  
        vm.prank(centralBank);
        compliance.blacklistAccount(user);
        vm.prank(centralBank);
        compliance.unblacklistAccount(user);
        vm.prank(user);
        token.transfer(address(0x7), 1_000 * 10 ** 18);
        assertEq(token.balanceOf(address(0x7)), 1_000 * 10 ** 18);
    }

    function testRevert_If_NonCentralBankMint() public {
        vm.prank(commercialBank);
        vm.expectRevert("Unauthorized()");
        token.mint(commercialBank, 10_000 * 10 ** 18);
    }

    function testRevert_If_NonCentralBankBurn() public {
        vm.prank(commercialBank);
        vm.expectRevert("Unauthorized()");
        token.burn(commercialBank, 5_000 * 10 ** 18);
    }

    function testRevert_If_NonCommercialBankBankTransfer() public {
        vm.prank(user);
        vm.expectRevert("Unauthorized()");
        token.bankTransfer(user, address(0x8), 1_000 * 10 ** 18);
    }

}
