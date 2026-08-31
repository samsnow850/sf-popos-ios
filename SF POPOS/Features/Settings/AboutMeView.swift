//
//  AboutMeView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

struct AboutMeView: View {
    @State private var selectedURL: URL?
    @State private var profileImage: UIImage?
    @State private var appearAnimation = false
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Hero Profile Section
                HeroProfileSection(
                    image: profileImage,
                    appear: appearAnimation
                )
                .padding(.horizontal, 16)
                .padding(.top, 8)
                
                // About Section
                AboutMeSection(appear: appearAnimation)
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // Story Section
                StorySection(appear: appearAnimation)
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // Quick Facts Grid
                QuickFactsGrid(appear: appearAnimation)
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // Connect Section
                ConnectSection(
                    appear: appearAnimation,
                    selectedURL: $selectedURL
                )
                .padding(.horizontal, 16)
                .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                .padding(.bottom, horizontalSizeClass == .compact ? 24 : 40)
            }
        }
        .navigationTitle("nav.about_me".localized)
        .navigationBarTitleDisplayMode(.inline)
        .inAppSafariSheet(url: $selectedURL)
        .onAppear {
            appearAnimation = true
            loadProfileImage()
        }
    }
    
    private func loadProfileImage() {
        // Load profile image from assets
        if let image = UIImage(named: "Samuel-Snow") {
            profileImage = image
        }
    }
}

// MARK: - About Me Components

// Hero Profile Section
struct HeroProfileSection: View {
    let image: UIImage?
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var heroHeight: CGFloat {
        horizontalSizeClass == .compact ? 280 : 400
    }
    
    private var nameFontSize: CGFloat {
        horizontalSizeClass == .compact ? 32 : 42
    }
    
    private var roleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 14 : 16
    }
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Background Image or Gradient
            if let image = image {
                GeometryReader { geometry in
                    VStack {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(
                                width: geometry.size.width,
                                height: heroHeight + (horizontalSizeClass == .compact ? 100 : 140)
                            )
                        Spacer()
                    }
                }
                .frame(height: heroHeight)
                .clipped()
                .overlay {
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.8)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            } else {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.3),
                                Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.6)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(height: heroHeight)
            }
            
            // Overlay Content
            VStack(alignment: .leading, spacing: 8) {
                Text("about_me.name".localized)
                    .font(.system(size: nameFontSize, weight: .black))
                    .foregroundColor(.white)
                    .tracking(-0.5)
                
                HStack(spacing: 8) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: roleFontSize))
                    Text("about_me.location".localized)
                        .font(.system(size: roleFontSize))
                }
                .foregroundColor(.white.opacity(0.9))
                
                Text("about_me.role".localized)
                    .font(.system(size: roleFontSize))
                    .foregroundColor(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .fontWeight(.semibold)
                
                Rectangle()
                    .fill(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .frame(width: horizontalSizeClass == .compact ? 40 : 48, height: 4)
                    .cornerRadius(2)
            }
            .padding(horizontalSizeClass == .compact ? 16 : 24)
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 20)
            .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1), value: appear)
        }
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
    }
}

// About Me Section
struct AboutMeSection: View {
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 28 : 36
    }
    
    private var descriptionFontSize: CGFloat {
        horizontalSizeClass == .compact ? 14 : 16
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 12 : 16) {
            // Label
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .frame(width: 8, height: 8)
                Text("about_me.about_samuel".localized)
                    .font(.system(size: horizontalSizeClass == .compact ? 10 : 12, weight: .bold))
                    .foregroundColor(.secondary)
                    .tracking(2)
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 10)
            .animation(.easeOut(duration: 0.5).delay(0.2), value: appear)
            
            // Description
            Text("about_me.about_description".localized)
                .font(.system(size: descriptionFontSize))
                .foregroundColor(.secondary)
                .lineSpacing(4)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.3), value: appear)
        }
    }
}

// Story Section
struct StorySection: View {
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 28 : 36
    }
    
    private var storyFontSize: CGFloat {
        horizontalSizeClass == .compact ? 14 : 16
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 12 : 16) {
            // Label
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .frame(width: 8, height: 8)
                Text("about_me.why_created".localized)
                    .font(.system(size: horizontalSizeClass == .compact ? 10 : 12, weight: .bold))
                    .foregroundColor(.secondary)
                    .tracking(2)
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 10)
            .animation(.easeOut(duration: 0.5).delay(0.4), value: appear)
            
            // Title
            Text("about_me.story_title".localized)
                .font(.system(size: titleFontSize, weight: .black))
                .foregroundColor(.primary)
                .tracking(-1)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.5), value: appear)
            
            // Story Part 1
            Text("about_me.story_part1".localized)
                .font(.system(size: storyFontSize))
                .foregroundColor(.secondary)
                .lineSpacing(4)
                .padding(.leading, 16)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.3))
                        .frame(width: 4)
                }
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.6), value: appear)
            
            // Story Part 2
            Text("about_me.story_part2".localized)
                .font(.system(size: storyFontSize))
                .foregroundColor(.secondary)
                .lineSpacing(4)
                .padding(.leading, 16)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.3))
                        .frame(width: 4)
                }
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.7), value: appear)
        }
    }
}

// Quick Facts Grid
struct QuickFactsGrid: View {
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 16 : 24) {
            Text("about_me.quick_facts".localized)
                .font(.system(size: horizontalSizeClass == .compact ? 10 : 12, weight: .black))
                .foregroundColor(.primary)
                .tracking(2)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.8), value: appear)
            
            // Grid Layout
            VStack(spacing: horizontalSizeClass == .compact ? 12 : 16) {
                HStack(spacing: horizontalSizeClass == .compact ? 12 : 16) {
                    QuickFactCard(
                        icon: "graduationcap.fill",
                        title: "about_me.fact.student".localized,
                        subtitle: "about_me.fact.student_subtitle".localized,
                        delay: 0.9,
                        appear: appear
                    )
                    
                    QuickFactCard(
                        icon: "iphone",
                        title: "about_me.fact.ios_dev".localized,
                        subtitle: "about_me.fact.ios_dev_subtitle".localized,
                        delay: 0.95,
                        appear: appear
                    )
                }
                
                HStack(spacing: horizontalSizeClass == .compact ? 12 : 16) {
                    QuickFactCard(
                        icon: "building.2.fill",
                        title: "about_me.fact.sf_local".localized,
                        subtitle: "about_me.fact.sf_local_subtitle".localized,
                        delay: 1.0,
                        appear: appear
                    )
                    
                    QuickFactCard(
                        icon: "laptopcomputer",
                        title: "about_me.fact.tech".localized,
                        subtitle: "about_me.fact.tech_subtitle".localized,
                        delay: 1.05,
                        appear: appear
                    )
                }
            }
        }
    }
}

// Quick Fact Card
struct QuickFactCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let delay: Double
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var iconSize: CGFloat {
        horizontalSizeClass == .compact ? 24 : 28
    }
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 14 : 16
    }
    
    private var subtitleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 11 : 12
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 8 : 10) {
            Image(systemName: icon)
                .font(.system(size: iconSize))
                .foregroundColor(Color(red: 0.075, green: 0.925, blue: 0.427))
            
            Text(title)
                .font(.system(size: titleFontSize, weight: .bold))
                .foregroundColor(.primary)
            
            Text(subtitle)
                .font(.system(size: subtitleFontSize))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(horizontalSizeClass == .compact ? 16 : 20)
        .background {
            Color(.systemBackground)
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                }
        }
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
        .opacity(appear ? 1 : 0)
        .scaleEffect(appear ? 1 : 0.9)
        .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(delay), value: appear)
    }
}

// Connect Section
struct ConnectSection: View {
    let appear: Bool
    @Binding var selectedURL: URL?
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 20 : 24
    }
    
    private var descriptionFontSize: CGFloat {
        horizontalSizeClass == .compact ? 13 : 14
    }
    
    var body: some View {
        Button(action: {
            if let url = URL(string: "https://snowstudios.app/") {
                openURL(url, selectedURL: $selectedURL)
            }
        }) {
            ZStack(alignment: .topTrailing) {
                VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 10 : 12) {
                    HStack {
                        Image(systemName: "globe")
                            .font(.system(size: horizontalSizeClass == .compact ? 28 : 32))
                            .foregroundColor(.white)
                        
                        Spacer()
                        
                        Image(systemName: "arrow.right")
                            .font(.system(size: horizontalSizeClass == .compact ? 20 : 24, weight: .bold))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    
                    Text("about_me.lets_connect".localized)
                        .font(.system(size: titleFontSize, weight: .black))
                        .foregroundColor(.white)
                    
                    Text("about_me.visit_website".localized)
                        .font(.system(size: descriptionFontSize))
                        .foregroundColor(.white.opacity(0.9))
                        .lineSpacing(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(horizontalSizeClass == .compact ? 18 : 24)
                .background {
                    ZStack {
                        Color(red: 0.075, green: 0.925, blue: 0.427)
                        Image(systemName: "globe")
                            .font(.system(size: horizontalSizeClass == .compact ? 100 : 120))
                            .foregroundColor(.white.opacity(0.1))
                            .offset(x: 30, y: 30)
                    }
                }
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
            }
        }
        .buttonStyle(.plain)
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 20)
        .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(1.1), value: appear)
    }
}
