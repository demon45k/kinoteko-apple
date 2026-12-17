import SwiftUI
import CoreImage.CIFilterBuiltins

struct TVAuthView: View {
    @EnvironmentObject var auth: AuthManager
    @State private var pairCode: TVPairCodeResponse?
    @State private var statusText: String = "Получение кода подключения..."
    @State private var manualToken: String = ""
    @State private var showManualInput: Bool = false
    @State private var pollTask: Task<Void, Never>?

    var body: some View {
        HStack(spacing: 80) {
            VStack(alignment: .leading, spacing: 28) {
                Text("KINOTEKO")
                    .font(.system(size: 60, weight: .black, design: .rounded))
                    .tracking(6)
                    .foregroundColor(KinotekoConfig.accentColor)

                Text("Вход в Apple TV")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundColor(.white)

                VStack(alignment: .leading, spacing: 14) {
                    stepRow(num: "1", text: "Отсканируйте QR-код телефоном или откройте @Kinoteko_Bot")
                    stepRow(num: "2", text: "Нажмите «Подключить ТВ» и введите 5 цифр с экрана")
                    stepRow(num: "3", text: "Apple TV войдёт автоматически и синхронизирует VIP")
                }

                if let code = pairCode {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("КОД ПОДКЛЮЧЕНИЯ")
                            .font(.caption)
                            .tracking(3)
                            .foregroundColor(.gray)
                        Text(code.shortCode.map(String.init).joined(separator: "  "))
                            .font(.system(size: 64, weight: .heavy, design: .monospaced))
                            .foregroundColor(KinotekoConfig.accentLightColor)
                    }
                    .padding(.top, 8)
                }

                Text(statusText)
                    .font(.callout)
                    .foregroundColor(.gray)

                HStack(spacing: 24) {
                    Button("Обновить код") {
                        startPairing()
                    }
                    Button("Ввести токен вручную") {
                        showManualInput = true
                    }
                }
                .padding(.top, 8)
            }
            .frame(maxWidth: 820, alignment: .leading)

            VStack(spacing: 20) {
                if let urlStr = pairCode?.pairUrl, let qrImage = generateQR(from: urlStr) {
                    Image(uiImage: qrImage)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 380, height: 380)
                        .padding(24)
                        .background(Color.white)
                        .cornerRadius(28)
                        .shadow(color: KinotekoConfig.accentColor.opacity(0.35), radius: 30)
                } else {
                    RoundedRectangle(cornerRadius: 28)
                        .fill(KinotekoConfig.surfaceColor)
                        .frame(width: 428, height: 428)
                        .overlay(ProgressView().tint(KinotekoConfig.accentColor))
                }
                Text("sync.kinoteko.online")
                    .font(.headline)
                    .foregroundColor(.gray)
            }
        }
        .padding(80)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [KinotekoConfig.backgroundColor, Color(red: 22/255, green: 14/255, blue: 12/255)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ).ignoresSafeArea()
        )
        .onAppear { startPairing() }
        .onDisappear { pollTask?.cancel() }
        .sheet(isPresented: $showManualInput) {
            VStack(spacing: 32) {
                Text("Введите VIP токен")
                    .font(.title2.bold())
                TextField("Токен из @Kinoteko_Bot", text: $manualToken)
                    .frame(width: 600)
                if let err = auth.errorMessage {
                    Text(err).foregroundColor(.red)
                }
                HStack(spacing: 24) {
                    Button("Отмена") { showManualInput = false }
                    Button("Войти") {
                        Task {
                            let ok = await auth.verify(token: manualToken)
                            if ok { showManualInput = false }
                        }
                    }
                }
            }
            .padding(60)
        }
    }

    private func stepRow(num: String, text: String) -> some View {
        HStack(spacing: 16) {
            Text(num)
                .font(.headline.bold())
                .foregroundColor(.white)
                .frame(width: 40, height: 40)
                .background(KinotekoConfig.accentColor)
                .clipShape(Circle())
            Text(text)
                .font(.title3)
                .foregroundColor(.white.opacity(0.9))
        }
    }

    private func startPairing() {
        pollTask?.cancel()
        statusText = "Получение кода подключения..."
        pollTask = Task {
            do {
                let res = try await auth.requestTVPairCode()
                await MainActor.run {
                    self.pairCode = res
                    self.statusText = "⏳ Ожидание подтверждения..."
                }
                while !Task.isCancelled {
                    try await Task.sleep(nanoseconds: 2_500_000_000)
                    let st = try await auth.pollTVPairCode(res.shortCode)
                    if st.status == "paired" {
                        await MainActor.run { self.statusText = "✅ Подключено!" }
                        break
                    } else if st.status == "expired" || st.status == "invalid" {
                        await MainActor.run { self.statusText = "Код истёк — нажмите «Обновить код»" }
                        break
                    }
                }
            } catch {
                if !Task.isCancelled {
                    await MainActor.run {
                        self.statusText = "Ошибка сети. Проверьте подключение или введите токен вручную."
                    }
                }
            }
        }
    }

    private func generateQR(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let outputImage = filter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        guard let cgimg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgimg)
    }
}

struct TVAccountView: View {
    @EnvironmentObject var auth: AuthManager

    var body: some View {
        VStack(spacing: 32) {
            Text("KINOTEKO VIP")
                .font(.system(size: 48, weight: .black, design: .rounded))
                .foregroundColor(KinotekoConfig.accentColor)

            VStack(spacing: 16) {
                if let st = auth.vipStatus, st.isActive {
                    Label("Подписка активна", systemImage: "checkmark.seal.fill")
                        .font(.title2.bold())
                        .foregroundColor(.green)
                    if st.unlimited == true {
                        Text("Тариф: Безлимитный")
                            .font(.title3)
                            .foregroundColor(.white.opacity(0.85))
                    } else if let exp = st.expiresFormatted, let days = st.daysLeft {
                        Text("Действует до: \(exp) (осталось \(days) дн.)")
                            .font(.title3)
                            .foregroundColor(.white.opacity(0.85))
                    }
                }
                Text("Сервер: kinoteko.online")
                    .foregroundColor(.gray)
            }
            .padding(40)
            .background(KinotekoConfig.surfaceColor)
            .cornerRadius(24)

            HStack(spacing: 28) {
                Button("Обновить статус") {
                    Task { await auth.verifyStoredToken() }
                }
                Button("Выйти из аккаунта", role: .destructive) {
                    auth.logout()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(KinotekoConfig.backgroundColor.ignoresSafeArea())
    }
}
