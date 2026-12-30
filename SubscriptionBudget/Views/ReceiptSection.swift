import PhotosUI
import SwiftUI

struct ReceiptSection: View {
    @Environment(\.locale) private var locale
    @Binding var photo: Data?
    @Binding var isLoading: Bool
    let makeFile: (Data) -> ReceiptFile
    let amount: Money?
    let useTotal: (Money) -> Void
    @State private var picked: PhotosPickerItem?
    @State private var isShown = false
    @State private var isScanning = false
    @State private var failure: String?
    @State private var total: Money?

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
                .sheet(isPresented: $isShown) { ReceiptView(file: makeFile(data)) }
                .task(id: data) {
                    total = nil
                    total = await Task.detached { ReceiptReader.total(in: data) }.value
                }
                if let total {
                    totalRow(total)
                }
                Button("사진 지우기", systemImage: "trash", role: .destructive) {
                    photo = nil
                }
            } else {
                if ReceiptCamera.isAvailable {
                    Button("영수증 찍기", systemImage: "camera") {
                        failure = nil
                        isScanning = true
                    }
                    .disabled(isLoading)
                    .fullScreenCover(isPresented: $isScanning) {
                        ReceiptCamera { result in
                            isScanning = false
                            Task { await keep(result) }
                        }
                        .ignoresSafeArea()
                    }
                }
                PhotosPicker(selection: $picked, matching: .images) {
                    Label(isLoading ? "사진을 불러오고 있어요" : "영수증 사진 붙이기", systemImage: "photo")
                }
                .disabled(isLoading)
                .onChange(of: picked) {
                    guard let picked else { return }
                    Task { await load(picked) }
                }
                if let failure {
                    Text(failure)
                        .foregroundStyle(Color.warning)
                }
            }
        } footer: {
            Text("사진은 CSV 파일에 들어가지 않아요.")
                .foregroundStyle(Color.supporting)
        }
    }

    @ViewBuilder
    private func totalRow(_ total: Money) -> some View {
        let text = total.formatted(locale: locale)
        if total == amount {
            Label("영수증 금액 \(text)과 같아요", systemImage: "checkmark.circle")
                .foregroundStyle(Color.supporting)
        } else {
            Button {
                useTotal(total)
            } label: {
                Label("영수증에서 읽은 \(text) 넣기", systemImage: "text.viewfinder")
            }
            .accessibilityHint("금액 칸을 채워요. 저장하기 전에 확인해 주세요")
        }
    }

    private func load(_ item: PhotosPickerItem) async {
        isLoading = true
        failure = nil
        let original = try? await item.loadTransferable(type: Data.self)
        let shrunk = await Task.detached { original.flatMap { ReceiptPhoto.shrunk($0) } }.value
        photo = shrunk
        failure = shrunk == nil ? "사진을 불러오지 못했어요. 다른 사진을 골라 주세요" : nil
        picked = nil
        isLoading = false
    }

    private func keep(_ result: Result<[UIImage], Error>) async {
        guard let pages = try? result.get() else {
            failure = "카메라를 쓸 수 없어요. 설정에서 허용했는지 확인해 주세요"
            return
        }
        guard !pages.isEmpty else { return }
        isLoading = true
        photo = await Task.detached { ReceiptPhoto.joined(pages) }.value
        failure = photo == nil ? "찍은 사진을 저장하지 못했어요. 다시 찍어 주세요" : nil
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
    let file: ReceiptFile

    var body: some View {
        NavigationStack {
            ScrollView {
                ReceiptImage(data: file.photo)
                    .accessibilityLabel("영수증 사진")
            }
            .navigationTitle("영수증")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    ShareLink(item: file, preview: SharePreview(file.name)) {
                        Label("사진 보내기", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
    }
}
