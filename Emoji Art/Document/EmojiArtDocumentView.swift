//
//  EmojiArtDocumentView.swift
//  Emoji Art
//
//  Created by CS193p Instructor on 5/8/23.
//  Copyright (c) 2023 Stanford University
//

import SwiftUI
import Foundation

struct EmojiArtDocumentView: View {
    typealias Emoji = EmojiArt.Emoji
    
    @ObservedObject var document: EmojiArtDocument
    
    @State var showingDeleteConfirmation = false
    @State var isDeleting = false
    
    private let paletteEmojiSize: CGFloat = 40

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button() {
                    showingDeleteConfirmation = true
                } label: {
                    VStack {
                        Image(systemName: "trash")
                        Text("Delete")
                    }
                    .padding()
                    .foregroundStyle(.white)
                    .background(RoundedRectangle(cornerRadius: 10).fill(document.hasChosenEmojis ? .red : .gray))
                }
                .disabled(!document.hasChosenEmojis)
                .padding()
                
                .confirmationDialog(
                    "Delete \(document.emojis.filter({ $0.isChosen }).count) selected emoji(s)?",
                    isPresented: $showingDeleteConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("Delete", role: .destructive) {
                        deleteSelectedEmojis()
                    }
                    Button("Cancel", role: .cancel) { }
                }
            }
            
            documentBody
            
            PaletteChooser()
                .font(.system(size: paletteEmojiSize))
                .padding(.horizontal)
                .scrollIndicators(.hidden)
        }
    }
    
    private func deleteSelectedEmojis() {
        withAnimation(.easeOut(duration: 0.2)) {
            isDeleting = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            document.deleteChosenEmoji()
            isDeleting = false
        }
    }
    
    private var documentBody: some View {
        GeometryReader { geometry in
            ZStack {
                Color.white
                documentContents(in: geometry)
                    .scaleEffect(zoom * gestureZoom)
                    .offset(pan + gesturePan)
            }
            .gesture(panGesture.simultaneously(with: zoomGesture))
            .dropDestination(for: Sturldata.self) { sturldatas, location in
                return drop(sturldatas, at: location, in: geometry)
            }
        }
    }
    
    @ViewBuilder
    private func documentContents(in geometry: GeometryProxy) -> some View {
        AsyncImage(url: document.background) { phase in
            if let image = phase.image {
                image
            } else if let url = document.background {
                if phase.error != nil {
                    Text("\(url)")
                } else {
                    ProgressView()
                }
            }
        }
            .position(Emoji.Position.zero.in(geometry))
            .onTapGesture {
                withAnimation {
                    document.unselectAll()
                }
            }
        
        ForEach(document.emojis) { emoji in
                emojiView(emoji, in: geometry)
                    .gesture(emoji.isChosen ? selectedEmojiPanGesture.simultaneously(with: selectedEmojiPinchGesture) : nil)
        }
    }
    
    private func emojiView(_ emoji: Emoji, in geometry: GeometryProxy) -> some View {
        let fontSize = CGFloat(emoji.size) * (emoji.isChosen ? selectedEmojisGestureZoom : 1)
        
        return Group {
            Text(emoji.string)
                .font(.system(size: fontSize))
                .border(emoji.isChosen ? .black : .clear)
                .position(positionForEmoji(emoji, in: geometry))
                .opacity(isDeleting && emoji.isChosen ? 0 : 1)
                .onTapGesture {
                    withAnimation {
                        document.changeChosenState(emoji.id)
                    }
                }
                
        }
    }

    //MARK: - Gestures
    
    @State private var zoom: CGFloat = 1
    @GestureState private var gestureZoom: CGFloat = 1
    
    @State private var pan: CGOffset = .zero
    @GestureState private var gesturePan: CGOffset = .zero
    
    @State private var selectedEmojisPan: CGOffset = .zero
    @GestureState private var selectedEmojisPanOffset: CGOffset = .zero
    
    @State private var selectedEmojisZoom: CGFloat = 1
    @GestureState private var selectedEmojisGestureZoom: CGFloat = 1
    
    // MARK: - Document Getsures
    
    private var zoomGesture: some Gesture {
        MagnificationGesture()
            .updating($gestureZoom) { inMotionPinchScale, gestureZoom, _ in
                gestureZoom = inMotionPinchScale
            }
            .onEnded { endingPinchScale in
                zoom *= endingPinchScale
            }
    }
    
    private var panGesture: some Gesture {
        DragGesture()
            .updating($gesturePan) { inMotionDragGestureValue, gesturePan, _ in
                gesturePan = inMotionDragGestureValue.translation
            }
            .onEnded { endingDragGestureValue in
                pan += endingDragGestureValue.translation
            }
    }
    
    //MARK: - Emojis Gestures
    
    private var selectedEmojiPanGesture: some Gesture {
            DragGesture(minimumDistance: 1)
                .updating($selectedEmojisPanOffset) { inMotionDragGestureValue, selectedEmojiGesturePan, _ in
                    if document.hasChosenEmojis {
                        selectedEmojiGesturePan = inMotionDragGestureValue.translation
                    }
                }
                .onEnded { value in
                    if document.hasChosenEmojis {
                        let offset = CGSize(
                            width: value.translation.width,
                            height: value.translation.height
                        )
                        document.moveSelectedEmojis(by: offset)
                    }
                }
        }
    
    private var selectedEmojiPinchGesture: some Gesture { //FIXME: need to animate scale while gesture in motion
        MagnificationGesture()
            .updating($selectedEmojisGestureZoom) { inMotionScaleValue, selectedEmojiZoom, _ in
                if document.hasChosenEmojis {
                    selectedEmojiZoom = inMotionScaleValue
                }
            }
            .onEnded { endingPinchScale in
                if document.hasChosenEmojis {
                    document.scaleSelectedEmojis(by: endingPinchScale)
                    selectedEmojisZoom *= endingPinchScale
                }
            }
    }
    
    
    //MARK: - Helper funcs
    
    private func drop(_ sturldatas: [Sturldata], at location: CGPoint, in geometry: GeometryProxy) -> Bool {
        for sturldata in sturldatas {
            switch sturldata {
            case .url(let url):
                document.setBackground(url)
                return true
            case .string(let emoji):
                document.addEmoji(
                    emoji,
                    at: emojiPosition(at: location, in: geometry),
                    size: paletteEmojiSize / zoom
                )
                return true
            default:
                break
            }
        }
        return false
    }
    
    private func emojiPosition(at location: CGPoint, in geometry: GeometryProxy) -> Emoji.Position {
        let center = geometry.frame(in: .local).center
        return Emoji.Position(
            x: Int((location.x - center.x - pan.width) / zoom),
            y: Int(-(location.y - center.y - pan.height) / zoom)
        )
    }
    
    private func positionForEmoji(_ emoji: Emoji, in geometry: GeometryProxy) -> CGPoint {
        let basePosition = emoji.position.in(geometry)
        
        if emoji.isChosen {
            let offset = CGPoint(x: (selectedEmojisPan.width + selectedEmojisPanOffset.width),
                                 y: (selectedEmojisPan.height + selectedEmojisPanOffset.height))
            
            return CGPoint(
                x: basePosition.x + offset.x,
                y: basePosition.y + offset.y
            )
        }
        
        return basePosition
    }
}

struct EmojiArtDocumentView_Previews: PreviewProvider {
    static var previews: some View {
        EmojiArtDocumentView(document: EmojiArtDocument())
            .environmentObject(PaletteStore(named: "Preview"))
    }
}

