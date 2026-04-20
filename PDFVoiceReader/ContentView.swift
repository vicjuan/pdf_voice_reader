import SwiftUI
import PDFKit

struct ContentView: View {
    @StateObject var viewModel = PDFVoiceReaderVM()

    var body: some View {
        if viewModel.pdfDocument == nil {
            FilePickerView { url in
                viewModel.loadPDF(from: url)
            }
        } else {
            ReaderView(viewModel: viewModel)
        }
    }
}

// MARK: - Reader View

struct ReaderView: View {
    @ObservedObject var viewModel: PDFVoiceReaderVM

    var body: some View {
        VStack(spacing: 0) {
            PDFViewContainer(
                document: viewModel.pdfDocument!,
                pageIndex: viewModel.pageIndex
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            ControlBar(viewModel: viewModel)
        }
    }
}

// MARK: - Control Bar

struct ControlBar: View {
    @ObservedObject var viewModel: PDFVoiceReaderVM

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("第 \(viewModel.pageIndex + 1) 頁")
                    .font(.headline)
                Spacer()
                Text("共 \(viewModel.pageCount) 頁")
                    .font(.headline)
            }
            .padding(.horizontal)

            HStack(spacing: 40) {
                Button(action: { viewModel.previousPage() }) {
                    Image(systemName: "chevron.left.circle.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.blue)
                }

                VStack(spacing: 8) {
                    Circle()
                        .fill(viewModel.isListening ? Color.red : Color.gray)
                        .frame(width: 50, height: 50)
                        .animation(.easeInOut(duration: 0.5), value: viewModel.isListening)

                    Text(viewModel.isListening ? "監聽中..." : "已停止")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Button(action: { viewModel.nextPage() }) {
                    Image(systemName: "chevron.right.circle.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.blue)
                }
            }
            .padding(.horizontal)

            if !viewModel.lastCommand.isEmpty {
                Text("最後指令：\(viewModel.lastCommand)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 16)
        .background(Color(.systemGray6))
    }
}

// MARK: - File Picker View

struct FilePickerView: View {
    var onPDFSelected: (URL) -> Void
    @State private var showFilePicker = false

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "doc.richtext")
                .font(.system(size: 80))
                .foregroundColor(.blue)

            Text("PDF 語音閱讀器")
                .font(.largeTitle)
                .bold()

            Text("選擇一個 PDF 檔案開始閱讀")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Button(action: { showFilePicker = true }) {
                Label("打開檔案", systemImage: "folder")
                    .frame(maxWidth: 300)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
            .fileImporter(
                isPresented: $showFilePicker,
                allowedContentTypes: [.pdf],
                onCompletion: { result in
                    switch result {
                    case .success(let url):
                        onPDFSelected(url)
                    case .failure(let error):
                        print("File selection failed: \(error)")
                    }
                }
            )

            Spacer()
        }
    }
}

// MARK: - PDF Display

struct PDFViewContainer: View {
    let document: PDFDocument
    let pageIndex: Int

    var body: some View {
        PDFRepresentable(document: document, pageIndex: pageIndex)
    }
}

struct PDFRepresentable: UIViewRepresentable {
    let document: PDFDocument
    let pageIndex: Int

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.displayMode = .singlePage
        pdfView.autoScales = true
        pdfView.document = document
        navigateToPage(pdfView)
        return pdfView
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document !== document {
            uiView.document = document
        }
        navigateToPage(uiView)
    }

    private func navigateToPage(_ pdfView: PDFView) {
        if let page = document.page(at: pageIndex) {
            pdfView.go(to: page)
        }
    }
}

#Preview {
    ContentView()
}
