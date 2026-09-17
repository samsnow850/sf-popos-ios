//
//  FeedbackFormView.swift
//  SF POPOS
//
//  Created for feedback form UI
//

import SwiftUI
import FirebaseAuth

struct FeedbackFormView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var feedbackManager = FeedbackManager.shared
    @ObservedObject private var authManager = AuthManager.shared
    
    @State private var deletionReasons: Set<String> = []
    @State private var featuresUsed: Set<String> = []
    @State private var whatCouldBeBetter: String = ""
    @State private var featureToComeBack: String = ""
    @State private var satisfactionRating: Int = 3
    @State private var canContact: Bool = false
    @State private var contactEmail: String = ""
    
    @State private var isLoading = false
    @State private var showSuccessAlert = false
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    
    private let deletionReasonOptions = [
        "feedback.deletion_reason.not_used_enough",
        "feedback.deletion_reason.confusing",
        "feedback.deletion_reason.could_not_find_popos",
        "feedback.deletion_reason.bugs",
        "feedback.deletion_reason.missing_features",
        "feedback.deletion_reason.just_trying",
        "feedback.deletion_reason.other"
    ]
    
    private let featuresUsedOptions = [
        "feedback.feature.map_view",
        "feedback.feature.list_view",
        "feedback.feature.filters",
        "feedback.feature.favorites",
        "feedback.feature.open_now",
        "feedback.feature.none"
    ]
    
    var body: some View {
        NavigationStack {
            Form {
                headerSection
                
                deletionReasonsSection
                
                featuresUsedSection
                
                whatCouldBeBetterSection
                
                featureToComeBackSection
                
                satisfactionSection
                
                contactSection
            }
            .navigationTitle("feedback.title".localized)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("button.cancel".localized) {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("feedback.submit".localized) {
                        submitFeedback()
                    }
                    .disabled(isLoading || !isFormValid)
                }
            }
            .neutralAlerts { host in
                host
                    .alert("feedback.success.title".localized, isPresented: $showSuccessAlert) {
                        Button("button.ok".localized) {
                            dismiss()
                        }
                    } message: {
                        Text("feedback.success.message".localized)
                    }
                    .alert("feedback.error.title".localized, isPresented: $showErrorAlert) {
                        Button("button.ok".localized) { }
                    } message: {
                        Text(errorMessage)
                    }
            }
            .overlay {
                if isLoading {
                    ZStack {
                        Color.black.opacity(0.3)
                            .ignoresSafeArea()
                        ProgressView()
                            .scaleEffect(1.5)
                    }
                }
            }
            .onAppear {
                // Auto-fill email if user is signed in
                if let userEmail = authManager.user?.email, contactEmail.isEmpty {
                    contactEmail = userEmail
                }
            }
            .onChange(of: canContact) { oldValue, newValue in
                // Auto-fill email when contact toggle is turned on
                if newValue && contactEmail.isEmpty, let userEmail = authManager.user?.email {
                    contactEmail = userEmail
                }
            }
        }
    }
    
    private var headerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Text("feedback.header.title".localized)
                    .font(.headline)
                
                Text("feedback.header.message".localized)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 8)
        }
    }
    
    private var deletionReasonsSection: some View {
        Section {
            ForEach(deletionReasonOptions, id: \.self) { reasonKey in
                Toggle(reasonKey.localized, isOn: Binding(
                    get: { deletionReasons.contains(reasonKey) },
                    set: { isOn in
                        if isOn {
                            deletionReasons.insert(reasonKey)
                        } else {
                            deletionReasons.remove(reasonKey)
                        }
                    }
                ))
            }
        } header: {
            Text("feedback.deletion_reasons.title".localized)
        } footer: {
            Text("feedback.deletion_reasons.footer".localized)
        }
    }
    
    private var featuresUsedSection: some View {
        Section {
            ForEach(featuresUsedOptions, id: \.self) { featureKey in
                Toggle(featureKey.localized, isOn: Binding(
                    get: { featuresUsed.contains(featureKey) },
                    set: { isOn in
                        if isOn {
                            featuresUsed.insert(featureKey)
                        } else {
                            featuresUsed.remove(featureKey)
                        }
                    }
                ))
            }
        } header: {
            Text("feedback.features_used.title".localized)
        } footer: {
            Text("feedback.features_used.footer".localized)
        }
    }
    
    private var whatCouldBeBetterSection: some View {
        Section {
            TextEditor(text: $whatCouldBeBetter)
                .frame(minHeight: 100)
        } header: {
            Text("feedback.what_could_be_better.title".localized)
        }
    }
    
    private var featureToComeBackSection: some View {
        Section {
            TextEditor(text: $featureToComeBack)
                .frame(minHeight: 100)
        } header: {
            Text("feedback.feature_to_come_back.title".localized)
        }
    }
    
    private var satisfactionSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Picker("feedback.satisfaction.title".localized, selection: $satisfactionRating) {
                    ForEach(1...5, id: \.self) { rating in
                        HStack {
                            Text("\(rating)")
                            Spacer()
                            HStack(spacing: 2) {
                                ForEach(1...5, id: \.self) { star in
                                    Image(systemName: star <= rating ? "star.fill" : "star")
                                        .foregroundColor(star <= rating ? .yellow : .gray)
                                        .font(.caption)
                                }
                            }
                        }
                        .tag(rating)
                    }
                }
                .pickerStyle(.menu)
                
                // Display selected rating with stars
                HStack {
                    Text("feedback.satisfaction.very_dissatisfied".localized)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(1...5, id: \.self) { star in
                            Image(systemName: star <= satisfactionRating ? "star.fill" : "star")
                                .foregroundColor(star <= satisfactionRating ? .yellow : .gray)
                                .font(.title3)
                        }
                    }
                    Spacer()
                    Text("feedback.satisfaction.very_satisfied".localized)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.vertical, 8)
        } header: {
            Text("feedback.satisfaction.title".localized)
        }
    }
    
    private var contactSection: some View {
        Section {
            Toggle("feedback.contact.title".localized, isOn: $canContact)
            
            if canContact {
                TextField("feedback.contact.email_placeholder".localized, text: $contactEmail)
                    .keyboardType(.emailAddress)
                    .autocapitalization(.none)
            }
        } header: {
            Text("feedback.contact.section_title".localized)
        } footer: {
            Text("feedback.contact.footer".localized)
        }
    }
    
    private var isFormValid: Bool {
        !deletionReasons.isEmpty
    }
    
    private func submitFeedback() {
        guard isFormValid else { return }
        
        isLoading = true
        
        let userId = authManager.user?.uid
        let email = authManager.user?.email
        
        let feedback = FeedbackSubmission(
            userId: userId,
            email: email,
            deletionReasons: Array(deletionReasons),
            featuresUsed: Array(featuresUsed),
            whatCouldBeBetter: whatCouldBeBetter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : whatCouldBeBetter.trimmingCharacters(in: .whitespacesAndNewlines),
            featureToComeBack: featureToComeBack.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : featureToComeBack.trimmingCharacters(in: .whitespacesAndNewlines),
            satisfactionRating: satisfactionRating,
            canContact: canContact,
            contactEmail: canContact && !contactEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? contactEmail.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        )
        
        feedbackManager.submitFeedback(feedback) { result in
            DispatchQueue.main.async {
                isLoading = false
                
                switch result {
                case .success:
                    showSuccessAlert = true
                case .failure(let error):
                    errorMessage = error.localizedDescription
                    showErrorAlert = true
                }
            }
        }
    }
}
