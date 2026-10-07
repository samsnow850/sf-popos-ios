//
//  ContributionPhotoLightboxView.swift
//  SF POPOS
//

import SwiftUI
import POPOSShared

struct ContributionPhotoLightboxView: View {
    private enum Photo {
        case local(UIImage)
        case catalog(POPOSImageRequest, String)
    }

    private let photos: [Photo]
    let onDismiss: () -> Void

    @State private var index: Int
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    init(images: [UIImage], initialIndex: Int, onDismiss: @escaping () -> Void) {
        self.photos = images.map(Photo.local)
        self.onDismiss = onDismiss
        _index = State(initialValue: min(max(initialIndex, 0), max(images.count - 1, 0)))
    }

    init(requests: [POPOSImageRequest], locationName: String, initialIndex: Int, onDismiss: @escaping () -> Void) {
        self.photos = requests.map { .catalog($0, locationName) }
        self.onDismiss = onDismiss
        _index = State(initialValue: min(max(initialIndex, 0), max(requests.count - 1, 0)))
    }

    @ViewBuilder
    private var photoContent: some View {
        switch photos[index] {
        case .local(let image):
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        case .catalog(let request, let name):
            POPOSPhotoView(
                request: request,
                contentMode: .fit,
                accessibilityDescription: "popos.image.accessibility.numbered".localized(with: name, index + 1, photos.count)
            )
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if photos.indices.contains(index) {
                photoContent
                    .id(index)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                scale = min(5, max(1, lastScale * value))
                            }
                            .onEnded { _ in
                                lastScale = scale
                                if scale <= 1.01 {
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        scale = 1
                                        lastScale = 1
                                        offset = .zero
                                        lastOffset = .zero
                                    }
                                }
                            }
                    )
                    .simultaneousGesture(
                        DragGesture()
                            .onChanged { value in
                                if scale > 1 {
                                    offset = CGSize(
                                        width: lastOffset.width + value.translation.width,
                                        height: lastOffset.height + value.translation.height
                                    )
                                }
                            }
                            .onEnded { value in
                                if scale > 1 {
                                    lastOffset = offset
                                } else if abs(value.translation.width) > 50,
                                          abs(value.translation.width) > abs(value.translation.height) {
                                    let next = index + (value.translation.width < 0 ? 1 : -1)
                                    index = min(max(next, 0), photos.count - 1)
                                    resetZoom()
                                }
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if scale > 1 {
                                scale = 1
                                lastScale = 1
                                offset = .zero
                                lastOffset = .zero
                            } else {
                                scale = 2.5
                                lastScale = 2.5
                            }
                        }
                    }
                    .padding()
            }

            VStack {
                HStack {
                    if photos.count > 1 {
                        Text("\(index + 1)/\(photos.count)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Button {
                        onDismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, .white.opacity(0.25))
                    }
                    .accessibilityLabel(Text("button.done".localized))
                }
                .padding()

                Spacer()

                if photos.count > 1 {
                    HStack {
                        Button {
                            resetZoom()
                            index = max(0, index - 1)
                        } label: {
                            Image(systemName: "chevron.left.circle.fill")
                                .font(.largeTitle)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .white.opacity(0.25))
                        }
                        .accessibilityLabel(Text("button.back".localized))
                        .disabled(index == 0)
                        .opacity(index == 0 ? 0.35 : 1)

                        Spacer()

                        Button {
                            resetZoom()
                            index = min(photos.count - 1, index + 1)
                        } label: {
                            Image(systemName: "chevron.right.circle.fill")
                                .font(.largeTitle)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .white.opacity(0.25))
                        }
                        .accessibilityLabel(Text("button.next".localized))
                        .disabled(index >= photos.count - 1)
                        .opacity(index >= photos.count - 1 ? 0.35 : 1)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 28)
                }
            }
        }
        .onChange(of: index) { _, _ in resetZoom() }
    }

    private func resetZoom() {
        scale = 1
        lastScale = 1
        offset = .zero
        lastOffset = .zero
    }
}
