//
//  AppleSignInCoordinator.swift
//  SF POPOS
//

import AuthenticationServices
import CryptoKit
import Security
import UIKit

/// Retain this object for the duration of the Sign in with Apple flow (`ASAuthorizationController` keeps weak refs to delegate).
final class AppleSignInCoordinator: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    typealias AppleSignInResult = (idToken: String, rawNonce: String, fullName: PersonNameComponents?)

    private var rawNonce: String?
    private let onComplete: (Result<AppleSignInResult, Error>) -> Void
    weak var presentingViewController: UIViewController?

    init(onComplete: @escaping (Result<AppleSignInResult, Error>) -> Void) {
        self.onComplete = onComplete
    }

    func start(from viewController: UIViewController) {
        presentingViewController = viewController
        let nonce = Self.randomNonceString()
        rawNonce = nonce

        let provider = ASAuthorizationAppleIDProvider()
        let request = provider.createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)

        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        if let window = presentingViewController?.view.window {
            return window
        }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap(\.windows).first { $0.isKeyWindow }
            ?? scenes.first?.windows.first
            ?? ASPresentationAnchor()
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let tokenData = credential.identityToken,
              let idToken = String(data: tokenData, encoding: .utf8),
              let nonce = rawNonce else {
            onComplete(.failure(NSError(
                domain: "AppleSignIn",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.apple_invalid_credential".localized]
            )))
            return
        }
        onComplete(.success((idToken, nonce, credential.fullName)))
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        if let authError = error as? ASAuthorizationError, authError.code == .canceled {
            onComplete(.failure(NSError(
                domain: "AppleSignIn",
                code: ASAuthorizationError.Code.canceled.rawValue,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.sign_in_cancelled".localized]
            )))
            return
        }
        onComplete(.failure(error))
    }

    private static func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        let charset: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""
        var remaining = length
        while remaining > 0 {
            var random: UInt8 = 0
            let status = SecRandomCopyBytes(kSecRandomDefault, 1, &random)
            guard status == errSecSuccess else {
                return UUID().uuidString.replacingOccurrences(of: "-", with: "")
            }
            if random < charset.count {
                result.append(charset[Int(random)])
                remaining -= 1
            }
        }
        return result
    }

    private static func sha256(_ input: String) -> String {
        let data = Data(input.utf8)
        let hash = SHA256.hash(data: data)
        return hash.map { String(format: "%02x", $0) }.joined()
    }
}
