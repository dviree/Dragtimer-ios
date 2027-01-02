import SwiftUI
import UIKit
import UserNotifications

final class NotificationDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

@main
@MainActor
struct DragtimerApp: App {
    @UIApplicationDelegateAdaptor(NotificationDelegate.self) private var notifications
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = WorkoutModel()

    var body: some Scene {
        WindowGroup {
            WorkoutScreen(model: model)
                .preferredColorScheme(.light)
                .onAppear { model.sceneChanged(scenePhase) }
                .onChange(of: scenePhase) { phase in model.sceneChanged(phase) }
        }
    }
}

@MainActor
struct WorkoutScreen: View {
    @ObservedObject var model: WorkoutModel
    @State private var showLiveDiagnostics = false
    @State private var showResults = false
    private let teal = Color(red: 0.08, green: 0.38, blue: 0.34)
    private let amber = Color(red: 0.64, green: 0.34, blue: 0.12)
    private let ink = Color(red: 0.11, green: 0.18, blue: 0.17)
    private let surface = Color(red: 0.89, green: 0.93, blue: 0.90)
    private let background = Color(red: 0.96, green: 0.97, blue: 0.95)

    private var phaseColor: Color {
        switch model.frame.phase {
        case .rest, .ready: return Color(red: 0.73, green: 0.13, blue: 0.20)
        case .pull, .done: return Color(red: 0.08, green: 0.46, blue: 0.22)
        case .idle: return teal
        }
    }

    private var primaryTitle: String {
        if model.running { return "Avsluta övningen" }
        return model.frame.phase == .done ? "Klar" : "Starta övningen"
    }

    var body: some View {
        GeometryReader { geo in
            let diameter = max(120, min(geo.size.width * 0.69, geo.size.height * 0.40, geo.size.height - 310))
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Dragtimer").font(.title2.bold()).foregroundStyle(ink)
                        Button { showResults = true } label: { Label("Resultat", systemImage: "calendar") }.foregroundStyle(teal)
                        Spacer()
                        Button { showLiveDiagnostics = true } label: {
                            Image(systemName: "info.circle")
                                .font(.title3)
                                .foregroundStyle(teal)
                                .accessibilityLabel("Live Activity-status")
                        }
                        .buttonStyle(.plain)
                    }
                    Text(model.frame.step).font(.caption.weight(.semibold)).foregroundStyle(teal)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 14)
                Button { showLiveDiagnostics = true } label: {
                    Label(model.liveStatus, systemImage: model.liveStatusOK ? "checkmark.circle.fill" : "exclamationmark.circle")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(model.liveStatusOK ? teal : amber)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .buttonStyle(.plain)
                .padding(.bottom, 10)

                Text(model.frame.phase.title)
                    .font(.largeTitle.bold())
                    .foregroundStyle(phaseColor)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.65)
                    .padding(.bottom, 10)
                ZStack {
                    Circle().stroke(surface, lineWidth: diameter * 0.035)
                    Circle().trim(from: 0, to: CGFloat(model.frame.fraction))
                        .stroke(phaseColor, style: StrokeStyle(lineWidth: diameter * 0.035, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        if model.frame.phase == .done {
                            Image(systemName: "checkmark").font(.system(size: diameter * 0.36, weight: .semibold))
                        } else {
                            Text("\(model.frame.seconds)")
                                .font(.system(size: diameter * 0.40, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            Text("sek").font(.subheadline)
                        }
                    }
                    .foregroundStyle(phaseColor)
                    .accessibilityLabel(model.frame.phase == .done ? "Klar" : "\(model.frame.seconds) sekunder kvar")
                }
                .frame(width: diameter, height: diameter)
                .padding(.vertical, 12)
                Text(model.frame.phase.instruction)
                    .font(.subheadline)
                    .foregroundStyle(ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                Spacer(minLength: 10)

                if model.frame.phase == .ready {
                    Button("Starta nu") { model.skipPreparation() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(teal)
                        .padding(.bottom, 8)
                }
                if model.frame.phase != .done {
                    Button { model.toggleSound() } label: {
                        Label(model.muted ? "LJUD AV" : "LJUD PÅ",
                              systemImage: model.muted ? "speaker.slash.fill" : "speaker.wave.3.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .foregroundStyle(teal)
                            .background(surface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 10)
                }
                Button { model.primaryTapped() } label: {
                    Text(primaryTitle)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(model.running ? ink : teal, in: Capsule())
                }
                .buttonStyle(.plain)
                if !model.running {
                    Button { model.reminderTapped() } label: {
                        Label(model.reminderText, systemImage: model.remindersDenied ? "bell.slash" : "bell")
                            .font(.caption)
                            .foregroundStyle(teal)
                            .multilineTextAlignment(.center)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 12)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(background.ignoresSafeArea())
        .sheet(isPresented: $showResults) { ExerciseResults(model: model) }
        .sheet(isPresented: $showLiveDiagnostics) {
            NavigationStack {
                List {
                    Section("Live Activity") {
                        Text(model.liveStatus).font(.headline)
                        Text(model.liveDetail)
                        LabeledContent("Tillåten i iOS", value: model.liveAllowed ? "Ja" : "Nej")
                        LabeledContent("Widgettillägg", value: model.installedWidgetIDs.isEmpty ? "Saknas" : "Installerat")
                        ForEach(model.installedWidgetIDs, id: \.self) { Text($0).font(.caption) }
                        LabeledContent("App-ID", value: Bundle.main.bundleIdentifier ?? "Okänt")
                    }
                    Section("Röst") {
                        LabeledContent("Svensk röst", value: model.voiceDetail)
                        if !model.enhancedVoiceAvailable {
                            Text("Hämta en svensk röst med förbättrad kvalitet i Inställningar → Hjälpmedel → VoiceOver → Tal. Dragtimer väljer den automatiskt.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Section {
                        Button("Öppna iOS-inställningar") { model.openAppSettings() }
                    } footer: {
                        Text("Live Activity ska visas på låsskärmen eller i Dynamic Island när ett pass pågår. Behåll appens widgettillägg vid installation.")
                    }
                }
                .navigationTitle("Live Activity")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klar") { showLiveDiagnostics = false } } }
            }
        }
    }
}

@MainActor
struct ExerciseResults: View {
    @ObservedObject var model: WorkoutModel
    @Environment(\.dismiss) private var dismiss
    @State private var weekOffset = 0
    private let teal = Color(red: 0.30, green: 0.59, blue: 0.63)
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        return c
    }
    private var days: [Date] {
        let c = calendar
        let monday = c.dateInterval(of: .weekOfYear, for: Date())!.start
        return (0..<7).compactMap { c.date(byAdding: .day, value: weekOffset * 7 + $0, to: monday) }
    }
    private func count(_ day: Date) -> Int {
        model.completedPasses.filter { calendar.isDate($0, inSameDayAs: day) }.count
    }
    var body: some View {
        VStack(spacing: 24) {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 12) {
                    Image(systemName: "stopwatch").font(.system(size: 48))
                    Text("TRÄNINGSRESULTAT").font(.title2.bold())
                }.frame(maxWidth: .infinity).padding(24)
                Button { dismiss() } label: { Image(systemName: "chevron.left").font(.title2).padding() }
            }.foregroundStyle(.white).background(teal)
            Text("MIN DAGLIGA TRÄNING").font(.title2.bold()).foregroundStyle(teal)
            Text(days.first?.formatted(.dateTime.year()) ?? "").font(.title3).foregroundStyle(teal)
            Spacer(minLength: 0)
            HStack(spacing: 5) {
                Button { weekOffset -= 1 } label: { Image(systemName: "chevron.left").font(.title2) }
                VStack(spacing: 12) {
                    HStack(spacing: 4) {
                        Text("").frame(width: 16)
                        ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                            Text(["M","T","O","T","F","L","S"][index]).frame(maxWidth: .infinity)
                        }
                    }
                    ForEach(1...3, id: \.self) { row in
                        HStack(spacing: 4) {
                            Text(String(row)).frame(width: 16)
                            HStack(spacing: 4) {
                                ForEach(days, id: \.self) { day in
                                    Circle().fill(count(day) >= row ? teal : .white)
                                        .overlay(Circle().strokeBorder(teal, lineWidth: 1))
                                        .frame(maxWidth: .infinity).aspectRatio(1, contentMode: .fit)
                                        .accessibilityLabel("Pass \(row), \(day.formatted(date: .abbreviated, time: .omitted)), \(count(day) >= row ? "klart" : "ej klart")")
                                }
                            }.padding(4).background(teal.opacity(0.30), in: Capsule())
                        }
                    }
                    HStack(spacing: 4) {
                        Text("").frame(width: 16)
                        ForEach(days, id: \.self) { day in
                            VStack(spacing: 4) {
                                Text(day.formatted(.dateTime.day()))
                                Text(day.formatted(.dateTime.month(.abbreviated))).font(.caption2)
                            }.frame(maxWidth: .infinity)
                        }
                    }
                }
                Button { weekOffset += 1 } label: { Image(systemName: "chevron.right").font(.title2) }
            }.foregroundStyle(teal).padding(.horizontal, 12)
            Spacer(minLength: 0)
            Button {
                if !model.running {
                    if model.frame.phase == .done { model.primaryTapped() }
                    model.primaryTapped()
                }
                dismiss()
            } label: {
                Text(model.running ? "Till pågående övning" : "Träna nu")
                    .font(.title3.bold()).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Color(red: 0.83, green: 0.32, blue: 0.55), in: RoundedRectangle(cornerRadius: 16))
            }.padding(.horizontal, 20).padding(.bottom, 20)
        }.background(Color.white)
    }
}
