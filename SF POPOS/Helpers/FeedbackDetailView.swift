//
//  FeedbackDetailView.swift
//  SF POPOS
//
//  Created for detailed feedback view with user account info
//

import SwiftUI
import FirebaseFirestore

struct FeedbackDetailView: View {
    let feedback: FeedbackSubmission
    @State private var userProfile: UserProfile?
    @State private var isLoadingProfile = false
    @State private var showOpenEmailAlert = false
    @State private var emailToOpen: String?
    
    private let db = Firestore.firestore()
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .short
        return formatter
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("feedback.detail.submitted".localized)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(dateFormatter.string(from: feedback.submittedAt))
                        .font(.headline)
                }
                .padding(.horizontal)
                .padding(.top)
                
                Divider()
                
                // User Account Information
                if feedback.userId != nil {
                    SectionView(title: "feedback.detail.user_account".localized) {
                        if isLoadingProfile {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                                .padding()
                        } else if let profile = userProfile {
                            VStack(alignment: .leading, spacing: 12) {
                                InfoRow(label: "account.name".localized, value: profile.name ?? "account.name.not_set".localized)
                                InfoRow(label: "account.email".localized, value: profile.email)
                                InfoRow(label: "account.user_id".localized, value: profile.uid)
                                if let createdAt = profile.createdAt {
                                    InfoRow(label: "account.created".localized, value: dateFormatter.string(from: createdAt))
                                }
                                if !profile.signUpMethods.isEmpty {
                                    InfoRow(
                                        label: "account.sign_up_method".localized,
                                        value: profile.signUpMethods.joined(separator: ", ")
                                    )
                                }
                            }
                            .padding()
                        } else {
                            Text("feedback.detail.no_account".localized)
                                .foregroundColor(.secondary)
                                .padding()
                        }
                    }
                } else {
                    SectionView(title: "feedback.detail.user_account".localized) {
                        Text("feedback.detail.not_signed_in".localized)
                            .foregroundColor(.secondary)
                            .padding()
                    }
                }
                
                // Feedback Content
                SectionView(title: "feedback.detail.feedback".localized) {
                    VStack(alignment: .leading, spacing: 20) {
                        // Satisfaction Rating
                        VStack(alignment: .leading, spacing: 8) {
                            Text("feedback.satisfaction.title".localized)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            HStack(spacing: 4) {
                                ForEach(1...5, id: \.self) { star in
                                    Image(systemName: star <= feedback.satisfactionRating ? "star.fill" : "star")
                                        .foregroundColor(star <= feedback.satisfactionRating ? .yellow : .gray)
                                        .font(.title3)
                                }
                            }
                        }
                        
                        Divider()
                        
                        // Deletion Reasons
                        if !feedback.deletionReasons.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("feedback.deletion_reasons.title".localized)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                ForEach(feedback.deletionReasons, id: \.self) { reason in
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("•")
                                        Text(reason.localized)
                                    }
                                    .font(.body)
                                }
                            }
                            
                            Divider()
                        }
                        
                        // Features Used
                        if !feedback.featuresUsed.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("feedback.features_used.title".localized)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                ForEach(feedback.featuresUsed, id: \.self) { feature in
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("•")
                                        Text(feature.localized)
                                    }
                                    .font(.body)
                                }
                            }
                            
                            Divider()
                        }
                        
                        // What Could Be Better
                        if let whatCouldBeBetter = feedback.whatCouldBeBetter, !whatCouldBeBetter.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("feedback.what_could_be_better.title".localized)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                Text(whatCouldBeBetter)
                                    .font(.body)
                            }
                            
                            Divider()
                        }
                        
                        // Feature to Come Back
                        if let featureToComeBack = feedback.featureToComeBack, !featureToComeBack.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("feedback.feature_to_come_back.title".localized)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                Text(featureToComeBack)
                                    .font(.body)
                            }
                            
                            Divider()
                        }
                        
                        // Contact Information
                        if feedback.canContact {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("feedback.contact.section_title".localized)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                if let contactEmail = feedback.contactEmail {
                                    Button {
                                        emailToOpen = contactEmail
                                        showOpenEmailAlert = true
                                    } label: {
                                        HStack {
                                            Image(systemName: "envelope")
                                                .foregroundColor(.primary)
                                            Text(contactEmail)
                                                .font(.body)
                                                .foregroundColor(.primary)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .neutralAlerts { host in
                                        host
                                            .alert("feedback.list.open_email_confirm".localized, isPresented: $showOpenEmailAlert) {
                                                Button("feedback.list.open_email".localized) {
                                                    openInMail(email: emailToOpen ?? "")
                                                }
                                                Button("Cancel", role: .cancel) {
                                                    emailToOpen = nil
                                                }
                                            }
                                    }
                                } else {
                                    Text("feedback.detail.no_contact_email".localized)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("feedback.detail.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .onAppear {
            if let userId = feedback.userId {
                loadUserProfile(userId: userId)
            }
        }
    }
    
    private func openInMail(email: String) {
        guard !email.isEmpty else { return }
        let subject = "Feedback for SF Popos app".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Feedback%20for%20SF%20Popos%20app"
        let mailto = "mailto:\(email)?subject=\(subject)"
        if let url = URL(string: mailto) {
            UIApplication.shared.open(url)
        }
        emailToOpen = nil
    }
    
    private func loadUserProfile(userId: String) {
        isLoadingProfile = true
        db.collection("users").document(userId).getDocument { document, error in
            DispatchQueue.main.async {
                isLoadingProfile = false
                
                if let error = error {
                    print("Error loading user profile: \(error.localizedDescription)")
                    return
                }
                
                guard let document = document, document.exists,
                      let data = document.data() else {
                    return
                }
                
                let name = data["name"] as? String
                let email = data["email"] as? String ?? ""
                let profilePictureURL = data["profilePictureURL"] as? String
                let signUpMethods = AuthManager.signUpMethodsFromFirestore(data)
                let createdAt = (data["createdAt"] as? Timestamp)?.dateValue()
                
                let role = data["role"] as? String
                userProfile = UserProfile(
                    uid: userId,
                    email: email,
                    name: name,
                    profilePictureURL: profilePictureURL,
                    signUpMethods: signUpMethods,
                    createdAt: createdAt,
                    role: role
                )
            }
        }
    }
}

struct SectionView<Content: View>: View {
    let title: String
    let content: Content
    
    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .padding(.horizontal)
            
            content
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .padding(.horizontal)
        }
    }
}

struct InfoRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
        }
    }
}
