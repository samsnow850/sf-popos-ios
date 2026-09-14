//
//  FeedbackManager.swift
//  SF POPOS
//
//  Created for handling feedback form submissions
//

import Foundation
import FirebaseFirestore
import FirebaseAuth

struct FeedbackSubmission: Codable {
    let id: String
    let userId: String?
    let email: String?
    let deletionReasons: [String]
    let featuresUsed: [String]
    let whatCouldBeBetter: String?
    let featureToComeBack: String?
    let satisfactionRating: Int
    let canContact: Bool
    let contactEmail: String?
    let submittedAt: Date
    
    init(
        id: String = UUID().uuidString,
        userId: String? = nil,
        email: String? = nil,
        deletionReasons: [String],
        featuresUsed: [String],
        whatCouldBeBetter: String?,
        featureToComeBack: String?,
        satisfactionRating: Int,
        canContact: Bool,
        contactEmail: String?,
        submittedAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.email = email
        self.deletionReasons = deletionReasons
        self.featuresUsed = featuresUsed
        self.whatCouldBeBetter = whatCouldBeBetter
        self.featureToComeBack = featureToComeBack
        self.satisfactionRating = satisfactionRating
        self.canContact = canContact
        self.contactEmail = contactEmail
        self.submittedAt = submittedAt
    }
    
    /// Trim limits applied before writing, so an oversized value is shortened here instead of
    /// being rejected by the backend after the user has already tapped Submit. `firestore.rules`
    /// allows more headroom than this (5000 characters of free text) so that builds already on
    /// the App Store, which do not trim at all, keep working.
    enum Limits {
        static let freeTextCharacters = 2000
        static let emailCharacters = 320
    }

    func toFirestoreData() -> [String: Any] {
        // `submittedAt` is the server's clock, not the device's: `firestore.rules` requires it to
        // equal `request.time` so a client cannot backdate or postdate a submission.
        var data: [String: Any] = [
            "id": id,
            "deletionReasons": deletionReasons,
            "featuresUsed": featuresUsed,
            "satisfactionRating": satisfactionRating,
            "canContact": canContact,
            "submittedAt": FieldValue.serverTimestamp()
        ]
        
        if let userId = userId {
            data["userId"] = userId
        }
        
        if let email = email {
            data["email"] = email
        }
        
        if let whatCouldBeBetter = whatCouldBeBetter, !whatCouldBeBetter.isEmpty {
            data["whatCouldBeBetter"] = String(whatCouldBeBetter.prefix(Limits.freeTextCharacters))
        }
        
        if let featureToComeBack = featureToComeBack, !featureToComeBack.isEmpty {
            data["featureToComeBack"] = String(featureToComeBack.prefix(Limits.freeTextCharacters))
        }
        
        if let contactEmail = contactEmail, !contactEmail.isEmpty {
            data["contactEmail"] = String(contactEmail.prefix(Limits.emailCharacters))
        }
        
        return data
    }
}

class FeedbackManager: ObservableObject {
    static let shared = FeedbackManager()
    
    private let db = Firestore.firestore()
    
    private init() {}
    
    /// Submits feedback. The form is open to signed-out users, so this does not require an
    /// account; `firestore.rules` constrains what a submission may contain instead.
    func submitFeedback(_ feedback: FeedbackSubmission, completion: @escaping (Result<Void, Error>) -> Void) {
        let feedbackData = feedback.toFirestoreData()

        db.collection("feedback").document(feedback.id).setData(feedbackData) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }
    
    func fetchAllFeedback(completion: @escaping (Result<[FeedbackSubmission], Error>) -> Void) {
        db.collection("feedback")
            .order(by: "submittedAt", descending: true)
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                guard let documents = snapshot?.documents else {
                    completion(.success([]))
                    return
                }
                
                let feedbacks = documents.compactMap { doc -> FeedbackSubmission? in
                    let data = doc.data()
                    guard let id = data["id"] as? String,
                          let deletionReasons = data["deletionReasons"] as? [String],
                          let featuresUsed = data["featuresUsed"] as? [String],
                          let satisfactionRating = data["satisfactionRating"] as? Int,
                          let canContact = data["canContact"] as? Bool,
                          let submittedAtTimestamp = data["submittedAt"] as? Timestamp else {
                        return nil
                    }
                    
                    return FeedbackSubmission(
                        id: id,
                        userId: data["userId"] as? String,
                        email: data["email"] as? String,
                        deletionReasons: deletionReasons,
                        featuresUsed: featuresUsed,
                        whatCouldBeBetter: data["whatCouldBeBetter"] as? String,
                        featureToComeBack: data["featureToComeBack"] as? String,
                        satisfactionRating: satisfactionRating,
                        canContact: canContact,
                        contactEmail: data["contactEmail"] as? String,
                        submittedAt: submittedAtTimestamp.dateValue()
                    )
                }
                
                completion(.success(feedbacks))
            }
    }
    
    func deleteFeedback(id: String, completion: @escaping (Result<Void, Error>) -> Void) {
        db.collection("feedback").document(id).delete { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }
}
