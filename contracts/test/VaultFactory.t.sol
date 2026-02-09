// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/VaultFactory.sol";

contract MockToken {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    function mint(address to, uint256 a) external { balanceOf[to] += a; }
    function approve(address s, uint256 a) external returns (bool) { allowance[msg.sender][s] = a; return true; }
    function transfer(address to, uint256 a) external returns (bool) {
        require(balanceOf[msg.sender] >= a); balanceOf[msg.sender] -= a; balanceOf[to] += a; return true;
    }
    function transferFrom(address f, address t, uint256 a) external returns (bool) {
        require(balanceOf[f] >= a && allowance[f][msg.sender] >= a);
        allowance[f][msg.sender] -= a; balanceOf[f] -= a; balanceOf[t] += a; return true;
    }
}

contract VaultFactoryTest is Test {
    VaultFactory factory;
    MockToken token;
    address alice = makeAddr("alice");
    Vault vault;

    function setUp() public {
        factory = new VaultFactory();
        token = new MockToken();
        address v = factory.createVault(address(token), "TestVault", 1000e18);
        vault = Vault(v);
        token.mint(alice, 500e18);
        vm.prank(alice); token.approve(address(vault), type(uint256).max);
    }

    // ─── Factory ─────────────────────────────────────────────────────
    function test_createVault() public view {
        assertEq(factory.vaultCount(), 1);
        assertTrue(factory.vaults(0) != address(0));
    }

    function test_create_zeroAsset() public { vm.expectRevert("zero asset"); factory.createVault(address(0), "x", 100); }
    function test_create_emptyName() public { vm.expectRevert("empty name"); factory.createVault(address(token), "", 100); }
    function test_create_zeroCap() public { vm.expectRevert("zero cap"); factory.createVault(address(token), "x", 0); }

    function test_vaultsByCreator() public view {
        address[] memory v = factory.getVaultsByCreator(address(this));
        assertEq(v.length, 1);
    }

    function test_multipleVaults() public {
        factory.createVault(address(token), "V2", 500e18);
        assertEq(factory.vaultCount(), 2);
        address[] memory v = factory.getVaultsByCreator(address(this));
        assertEq(v.length, 2);
    }

    // ─── Vault Deposit ───────────────────────────────────────────────
    function test_deposit() public {
        vm.prank(alice); vault.deposit(100e18);
        assertEq(vault.balanceOf(alice), 100e18);
        assertEq(vault.totalDeposits(), 100e18);
    }

    function test_deposit_zero() public { vm.prank(alice); vm.expectRevert("zero amount"); vault.deposit(0); }

    function test_deposit_capExceeded() public {
        token.mint(alice, 2000e18);
        vm.prank(alice); token.approve(address(vault), type(uint256).max);
        vm.prank(alice); vm.expectRevert("cap exceeded"); vault.deposit(1001e18);
    }

    function test_deposit_paused() public {
        vault.setPaused(true);
        vm.prank(alice); vm.expectRevert("paused"); vault.deposit(100e18);
    }

    // ─── Vault Withdraw ──────────────────────────────────────────────
    function test_withdraw() public {
        vm.prank(alice); vault.deposit(100e18);
        vm.prank(alice); vault.withdraw(50e18);
        assertEq(vault.balanceOf(alice), 50e18);
        assertEq(token.balanceOf(alice), 450e18);
    }

    function test_withdraw_zero() public { vm.prank(alice); vm.expectRevert("zero amount"); vault.withdraw(0); }
    function test_withdraw_insufficient() public { vm.prank(alice); vm.expectRevert("insufficient"); vault.withdraw(1); }

    // ─── Vault Admin ─────────────────────────────────────────────────
    function test_setPaused() public { vault.setPaused(true); assertTrue(vault.paused()); }
    function test_setCap() public { vault.setCap(5000e18); assertEq(vault.depositCap(), 5000e18); }
    function test_setPaused_notOwner() public { vm.prank(alice); vm.expectRevert("not owner"); vault.setPaused(true); }
}
