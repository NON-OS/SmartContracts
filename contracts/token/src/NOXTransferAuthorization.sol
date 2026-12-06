// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {SignatureChecker} from "@openzeppelin/contracts/utils/cryptography/SignatureChecker.sol";

/// @title  EIP-3009 transfers with authorization for NOX.
/// @notice A holder signs a transfer off-chain; anyone may submit it
///         (transferWithAuthorization), or only the payee may
///         (receiveWithAuthorization). Each authorization has a random nonce,
///         used once, and a validity window. An unused one can be cancelled.
///         The transfer takes the same path as transfer(): the same tax and
///         the same same-block resale rule apply.
///         A signature is accepted from an ordinary key (ECDSA) or from a
///         contract account through ERC-1271, so smart wallets, multisigs and
///         EIP-7702 accounts can sign too. Each call takes the signature as
///         (v, r, s) or as one byte string, the form contract wallets need.
/// @dev    No ordinary state variable: the used-nonce map lives at an
///         ERC-7201 slot, so this contract adds nothing to the proxy's
///         sequential layout and overlaps nothing an earlier version wrote.
abstract contract NOXTransferAuthorization {
    /// @custom:storage-location erc7201:nonos.nox.eip3009
    struct AuthorizationStorage {
        mapping(address authorizer => mapping(bytes32 nonce => bool)) used;
    }

    // keccak256(abi.encode(uint256(keccak256("nonos.nox.eip3009")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant AUTHORIZATION_SLOT = 0x4715f8c8ddbc92418eb40db5206ec53afde257c5a80df37896d58d9a49722400;

    bytes32 public constant TRANSFER_WITH_AUTHORIZATION_TYPEHASH = keccak256(
        "TransferWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce)"
    );
    bytes32 public constant RECEIVE_WITH_AUTHORIZATION_TYPEHASH = keccak256(
        "ReceiveWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce)"
    );
    bytes32 public constant CANCEL_AUTHORIZATION_TYPEHASH =
        keccak256("CancelAuthorization(address authorizer,bytes32 nonce)");

    event AuthorizationUsed(address indexed authorizer, bytes32 indexed nonce);
    event AuthorizationCanceled(address indexed authorizer, bytes32 indexed nonce);

    error AuthorizationNotYetValid();
    error AuthorizationExpired();
    error AuthorizationUsedOrCanceled();
    error InvalidSignature();
    error CallerMustBePayee();

    /// @notice Whether `authorizer` has used or cancelled `nonce`.
    function authorizationState(address authorizer, bytes32 nonce) external view returns (bool) {
        return _auth().used[authorizer][nonce];
    }

    function transferWithAuthorization(
        address from, address to, uint256 value, uint256 validAfter, uint256 validBefore, bytes32 nonce,
        uint8 v, bytes32 r, bytes32 s
    ) external {
        _transferAuth(from, to, value, validAfter, validBefore, nonce, abi.encodePacked(r, s, v));
    }

    function transferWithAuthorization(
        address from, address to, uint256 value, uint256 validAfter, uint256 validBefore, bytes32 nonce,
        bytes calldata signature
    ) external {
        _transferAuth(from, to, value, validAfter, validBefore, nonce, signature);
    }

    /// @notice As transferWithAuthorization, but only the payee may submit
    ///         it, so a watched mempool cannot front-run the payee's own call.
    function receiveWithAuthorization(
        address from, address to, uint256 value, uint256 validAfter, uint256 validBefore, bytes32 nonce,
        uint8 v, bytes32 r, bytes32 s
    ) external {
        _receiveAuth(from, to, value, validAfter, validBefore, nonce, abi.encodePacked(r, s, v));
    }

    function receiveWithAuthorization(
        address from, address to, uint256 value, uint256 validAfter, uint256 validBefore, bytes32 nonce,
        bytes calldata signature
    ) external {
        _receiveAuth(from, to, value, validAfter, validBefore, nonce, signature);
    }

    function cancelAuthorization(address authorizer, bytes32 nonce, uint8 v, bytes32 r, bytes32 s) external {
        _cancel(authorizer, nonce, abi.encodePacked(r, s, v));
    }

    function cancelAuthorization(address authorizer, bytes32 nonce, bytes calldata signature) external {
        _cancel(authorizer, nonce, signature);
    }

    function _transferAuth(
        address from, address to, uint256 value, uint256 validAfter, uint256 validBefore, bytes32 nonce,
        bytes memory signature
    ) private {
        _use(TRANSFER_WITH_AUTHORIZATION_TYPEHASH, from, to, value, validAfter, validBefore, nonce, signature);
        _authTransfer(from, to, value);
    }

    function _receiveAuth(
        address from, address to, uint256 value, uint256 validAfter, uint256 validBefore, bytes32 nonce,
        bytes memory signature
    ) private {
        if (to != msg.sender) revert CallerMustBePayee();
        _use(RECEIVE_WITH_AUTHORIZATION_TYPEHASH, from, to, value, validAfter, validBefore, nonce, signature);
        _authTransfer(from, to, value);
    }

    function _cancel(address authorizer, bytes32 nonce, bytes memory signature) private {
        AuthorizationStorage storage $ = _auth();
        if ($.used[authorizer][nonce]) revert AuthorizationUsedOrCanceled();
        _check(authorizer, keccak256(abi.encode(CANCEL_AUTHORIZATION_TYPEHASH, authorizer, nonce)), signature);
        $.used[authorizer][nonce] = true;
        emit AuthorizationCanceled(authorizer, nonce);
    }

    function _use(
        bytes32 typehash, address from, address to, uint256 value, uint256 validAfter, uint256 validBefore,
        bytes32 nonce, bytes memory signature
    ) private {
        if (block.timestamp <= validAfter) revert AuthorizationNotYetValid();
        if (block.timestamp >= validBefore) revert AuthorizationExpired();
        AuthorizationStorage storage $ = _auth();
        if ($.used[from][nonce]) revert AuthorizationUsedOrCanceled();
        _check(from, keccak256(abi.encode(typehash, from, to, value, validAfter, validBefore, nonce)), signature);
        $.used[from][nonce] = true;
        emit AuthorizationUsed(from, nonce);
    }

    /// @dev An ECDSA signature by `signer`, or `signer`'s own ERC-1271
    ///      approval of the digest. The zero address never signs.
    function _check(address signer, bytes32 structHash, bytes memory signature) private view {
        if (signer == address(0) || !SignatureChecker.isValidSignatureNow(signer, _authDigest(structHash), signature)) {
            revert InvalidSignature();
        }
    }

    function _auth() private pure returns (AuthorizationStorage storage $) {
        assembly {
            $.slot := AUTHORIZATION_SLOT
        }
    }

    /// @dev The token's EIP-712 digest of `structHash` (the permit domain).
    function _authDigest(bytes32 structHash) internal view virtual returns (bytes32);

    /// @dev Moves `value` from `from` to `to` exactly as transfer() would.
    function _authTransfer(address from, address to, uint256 value) internal virtual;
}
