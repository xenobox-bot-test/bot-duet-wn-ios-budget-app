import PhotosUI
import SwiftUI

struct ReceiptSection: View {
    @Binding var photo: Data?
    @Binding var isLoading: Bool
    @State private var picked: PhotosPickerItem?
    @State private var isShown = false
    @State private var hasFailed = false

    var body: some View {
        Section {
            if let data = photo {
                Button {
                    isShown = true
                } label: {
                    ReceiptImage(data: data)
                        .frame(maxWidth: .infinity, maxHeight: 160)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("영수증 사진 크게 보기")
                .sheet(isPresented: $isShown) { ReceiptView(data: data) }
                Button("사진 지우기", systemImage: "trash", role: .destructive) {
                    photo = nil
                }
            } else {
                PhotosPicker(selection: $picked, matching: .images) {
                    Label(isLoading ? "사진을 불러오고 있어요" : "영수증 사진 붙이기", systemImage: "photo")
                }
                .disabled(isLoading)
                .onChange(of: picked) {
                    guard let picked else { return }
                    Task { await load(picked) }
                }
                if hasFailed {
                    Text("사진을 불러오지 못했어요. 다른 사진을 골라 주세요")
                        .foregroundStyle(Color.warning)
                }
            }
        } footer: {
            Text("사진은 CSV 파일에 들어가지 않아요.")
                .foregroundStyle(Color.supporting)
        }
    }

    private func load(_ item: PhotosPickerItem) async {
        isLoading = true
        hasFailed = false
        let original = try? await item.loadTransferable(type: Data.self)
        let shrunk = await Task.detached { original.flatMap { ReceiptPhoto.shrunk($0) } }.value
        photo = shrunk
        hasFailed = shrunk == nil
        picked = nil
        isLoading = false
    }
}

private struct ReceiptImage: View {
    let data: Data

    var body: some View {
        if let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        }
    }
}

private struct ReceiptView: View {
    @Environment(\.dismiss) private var dismiss
    let data: Data

    var body: some View {
        NavigationStack {
            ScrollView {
                ReceiptImage(data: data)
                    .accessibilityLabel("영수증 사진")
            }
            .navigationTitle("영수증")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}
