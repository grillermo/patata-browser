import AppKit
import WebKit

@MainActor
final class WebController: NSViewController, WKNavigationDelegate, WKUIDelegate {
    private let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
    private let errorView = NSStackView()

    override func loadView() {
        view = NSView()

        let titleLabel = NSTextField(labelWithString: "No internet connection")
        let messageLabel = NSTextField(labelWithString: "Check the connection, then try again.")
        let retryButton = NSButton(title: "Retry", target: self, action: #selector(retry))

        webView.translatesAutoresizingMaskIntoConstraints = false
        errorView.translatesAutoresizingMaskIntoConstraints = false
        errorView.orientation = .vertical
        errorView.alignment = .centerX
        errorView.spacing = 8
        errorView.addArrangedSubview(titleLabel)
        errorView.addArrangedSubview(messageLabel)
        errorView.addArrangedSubview(retryButton)
        errorView.isHidden = true

        view.addSubview(webView)
        view.addSubview(errorView)

        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            errorView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            errorView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])

        webView.navigationDelegate = self
        webView.uiDelegate = self
        loadHome()
    }

    func loadHome() {
        errorView.isHidden = true
        webView.isHidden = false
        webView.load(URLRequest(url: URLPolicy.homeURL))
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url, URLPolicy.allows(url) else {
            decisionHandler(.cancel)
            return
        }

        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        errorView.isHidden = true
        webView.isHidden = false
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showLoadError(error)
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        showLoadError(error)
    }

    @objc private func retry() {
        loadHome()
    }

    private func showLoadError(_ error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        webView.isHidden = true
        errorView.isHidden = false
    }
}
