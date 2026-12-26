// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {Test} from "forge-std/Test.sol";
import {PlaneLyricCellNFT as Lyric} from "../src/PlaneLyricCellNFT.sol";

/// @dev The exact ABI from the baseline commit c33ac768. Never sends a real transaction.
interface ILiveSound {
    struct SoundLayer {
        uint8 voice;
        uint16 gainBps;
        int16 panBps;
        int8 octave;
        int16 detuneCents;
        uint8 pulses;
        int8 rotation;
        uint8 direction;
        uint16 durationCentiBeats;
        bool respond;
        bool muted;
        int8[] melody;
    }

    struct SoundWorldInput {
        string name;
        uint8 scale;
        int16 rootCents;
        uint16 speedBps;
        bool boardEnabled;
        uint32 epoch;
        bytes32 bundleHash;
        string bundleCid;
        SoundLayer[] layers;
    }
    function mintSoundWorld(SoundWorldInput calldata input) external payable returns (uint256);
    function transferFrom(address from, address to, uint256 tokenId) external;
    function ownerOf(uint256 tokenId) external view returns (address);
    function creatorOf(uint256 tokenId) external view returns (address);
    function totalSupply() external view returns (uint256);
    function name() external view returns (string memory);
    function symbol() external view returns (string memory);
}

/// @notice Run explicitly with forge test --match-contract SepoliaIntegrationTest --fork-url ... --fork-block-number ...
/// Default offline verification explicitly skips these tests rather than contacting an RPC.
contract SepoliaIntegrationTest is Test {
    address internal constant SOUND = 0xE059a4E65541DF3020D3d9b127Bcf96e6cA6C839;
    uint256 internal constant FEE = 0.005 ether;
    ILiveSound internal live = ILiveSound(SOUND);
    Lyric internal nft;
    address internal writer;
    address internal holder;
    address internal minter;
    uint256 internal initialNftBalance;

    function setUp() public {
        if (block.chainid != 11155111) {
            vm.skip(true);
            return;
        }
        require(SOUND.code.length != 0, "fork missing live dependency");
        nft = new Lyric();
        initialNftBalance = address(nft).balance;
        writer = makeAddr("fork-composer");
        holder = makeAddr("fork-holder");
        minter = makeAddr("fork-lyric-minter");
        vm.deal(writer, 1 ether);
        vm.deal(minter, 1 ether);
    }

    function _scaffold(string memory title) private pure returns (Lyric.LyricCellInput memory p) {
        p.title = title;
        p.artist = "Original fork exercise";
        p.totalBeats = 64;
        p.slices = new Lyric.LyricSlice[](1);
        p.slices[0] = Lyric.LyricSlice(0, 16, 0, 160, 0, 320000, 4, 8, 0, "An original integration test");
    }

    function _mintSound() private returns (uint256 id) {
        ILiveSound.SoundWorldInput memory p;
        p.name = "Original integration study";
        p.speedBps = 1000;
        p.layers = new ILiveSound.SoundLayer[](1);
        p.layers[0].gainBps = 1000;
        p.layers[0].pulses = 1;
        p.layers[0].durationCentiBeats = 100;
        // A single repeated scale degree is a basic exercise, not a reconstruction of music.
        p.layers[0].melody = new int8[](1);
        vm.prank(writer);
        id = live.mintSoundWorld{value: FEE}(p);
    }

    function testForkLiveBaselineAndStandalone() public {
        assertEq(live.name(), "Tiled Planes Sound World");
        assertEq(live.symbol(), "PLNSND");
        assertEq(address(nft.soundNFT()), SOUND);
        vm.prank(minter);
        nft.mintLyricCell{value: FEE}(0, _scaffold("Standalone fork study"));
        assertEq(nft.pendingWithdrawals(nft.treasury()), FEE);
    }

    function testForkLinkedMintUsesLiveOwnerAndCreatorAfterTransfer() public {
        uint256 id = _mintSound();
        assertEq(live.ownerOf(id), writer);
        assertEq(live.creatorOf(id), writer);
        vm.prank(writer);
        live.transferFrom(writer, holder, id);
        vm.prank(minter);
        nft.mintLyricCell{value: FEE}(id, _scaffold("Linked fork study"));
        assertEq(nft.soundTokenIdOf(1), id);
        assertEq(nft.pendingWithdrawals(holder), 0.0035 ether);
        assertEq(nft.pendingWithdrawals(writer), 0.00075 ether);
        assertEq(nft.pendingWithdrawals(nft.treasury()), 0.00075 ether);
        vm.prank(holder);
        live.transferFrom(holder, writer, id);
        vm.prank(minter);
        nft.mintLyricCell{value: FEE}(id, _scaffold("Second linked fork study"));
        assertEq(nft.pendingWithdrawals(holder), 0.0035 ether);
        assertEq(nft.pendingWithdrawals(writer), 0.005 ether);
        uint256 holderBalanceBefore = holder.balance;
        vm.prank(holder);
        nft.withdraw();
        assertEq(holder.balance, holderBalanceBefore + 0.0035 ether);
        assertEq(nft.totalPendingWithdrawals() + initialNftBalance, address(nft).balance);
        (bool success,) = address(nft).staticcall{gas: 16_769_999}(abi.encodeCall(nft.tokenURI, (1)));
        assertTrue(success);
    }

    function testForkMissingParentRevertsWithoutCredits() public {
        uint256 missingId = live.totalSupply() + 1;
        vm.prank(minter);
        vm.expectRevert(abi.encodeWithSelector(Lyric.InvalidSoundToken.selector, missingId));
        nft.mintLyricCell{value: FEE}(missingId, _scaffold("Missing fork study"));
        assertEq(nft.totalSupply(), 0);
        assertEq(address(nft).balance, initialNftBalance);
    }
}
