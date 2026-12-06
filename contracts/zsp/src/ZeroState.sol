// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Counters.sol";

contract ZeroState is ERC721URIStorage, Ownable {
    using Counters for Counters.Counter;
    Counters.Counter private _tokenIdCounter;

    // Constants (fixed at deployment)
    uint256 public constant MAX_SUPPLY = 374;
    uint256 public constant MAX_PER_WALLET = 3;
    uint256 public constant MINT_PRICE = 0.125 ether;
    uint256 public constant NON_REWARD = 39_478.88 ether; // 39,478.88 NON (18 decimals)
    
    // Immutable addresses (your provided values)
    address public immutable NON_TOKEN = 0x035F220FACc8906Af745754002EFa1C043964F7A;
    address public immutable REWARD_VAULT = 0xA019f56d11e01318A051F216c987165f83F93639;
    address public immutable CREATOR_WALLET = 0xc3235a772926aC06ed9F866e88A36836803483Ac;

    // State
    string public baseURI;
    bool public claimingActive;
    mapping(address => uint256) public mintedCount;
    mapping(uint256 => bool) private _claimedTokens;

    constructor(string memory _baseURI) 
        ERC721("Zero-State Pass", "ZSP") 
    {
        baseURI = _baseURI;
        _transferOwnership(CREATOR_WALLET); // Creator gets admin rights
    }

    // Minting (users pay ETH → get NFT)
    function mint(uint256 quantity) external payable {
        require(quantity > 0, "Quantity: 1-3");
        require(_tokenIdCounter.current() + quantity <= MAX_SUPPLY, "Max supply reached");
        require(mintedCount[msg.sender] + quantity <= MAX_PER_WALLET, "Wallet limit");
        require(msg.value >= MINT_PRICE * quantity, "Insufficient ETH");

        for (uint256 i = 0; i < quantity; i++) {
            _tokenIdCounter.increment();
            uint256 tokenId = _tokenIdCounter.current();
            _safeMint(msg.sender, tokenId);
            _setTokenURI(tokenId, string(abi.encodePacked(baseURI, _toString(tokenId), ".json")));
        }
        mintedCount[msg.sender] += quantity;
        
        // Auto-forward ETH to creator
        (bool sent, ) = CREATOR_WALLET.call{value: msg.value}("");
        require(sent, "ETH transfer failed");
    }

    // Claiming (NFT holders get NON tokens)
    function claim(uint256 tokenId) external {
        require(claimingActive, "Claiming paused");
        require(ownerOf(tokenId) == msg.sender, "Not NFT owner");
        require(!_claimedTokens[tokenId], "Already claimed");

        _claimedTokens[tokenId] = true;
        
        bool success = IERC20(NON_TOKEN).transferFrom(
            REWARD_VAULT,
            msg.sender,
            NON_REWARD
        );
        require(success, "NON transfer failed");
    }

    // Admin controls
    function toggleClaiming(bool _active) external onlyOwner {
        claimingActive = _active;
    }

    function setBaseURI(string memory _newURI) external onlyOwner {
        baseURI = _newURI;
    }

    // Emergency fallbacks
    function withdrawStuckTokens(address _token) external onlyOwner {
        IERC20(_token).transfer(owner(), IERC20(_token).balanceOf(address(this)));
    }

    // Views
    function totalMinted() public view returns (uint256) {
        return _tokenIdCounter.current();
    }

    function hasClaimed(uint256 tokenId) public view returns (bool) {
        return _claimedTokens[tokenId];
    }

    // Internal
    function _toString(uint256 value) internal pure returns (string memory) {
        if (value == 0) return "0";
        uint256 temp = value;
        uint256 digits;
        while (temp != 0) {
            digits++;
            temp /= 10;
        }
        bytes memory buffer = new bytes(digits);
        while (value != 0) {
            buffer[--digits] = bytes1(uint8(48 + uint256(value % 10)));
            value /= 10;
        }
        return string(buffer);
    }
}
