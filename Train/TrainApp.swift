//
//  TrainApp.swift
//  Train
//
//  App entry point. Configures the SwiftData model container
//  and injects it into the view hierarchy.
//

import SwiftUI
import SwiftData
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif

@main
struct TrainApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    var sharedModelContainer: ModelContainer = Self.makeContainerForLaunch()

    /// Shared on-device coach instance. Uses MLX-Swift to run Gemma 4 E2B
    /// on-device. The weights download from Hugging Face only when the athlete
    /// opts in from the coach chat, and are cached locally for offline access.
    /// The model code itself lives in the AICoachRuntime package.
    ///
    /// Under `-uiTestSeed` this is the stub instead: a UI test must never
    /// trigger the multi-gigabyte model download, and the stub's scripted replies are
    /// what make the chat assertions deterministic.
    private let aiCoach: AICoachService = Self.makeCoachForLaunch()

    /// Shared HealthKit import service. Backed by a real `HKHealthStore`,
    /// used by the History tab's "Import from Apple Health" flow.
    private let healthKitImport: HealthKitImportService

    /// Notifies about new Apple Health workouts, Garmin's included (#37).
    /// A tapped notification opens the import sheet from `ContentView`.
    @State private var healthWatcher: HealthWorkoutWatcher

    /// The Google Sheets target. When the GoogleSignIn SPM package is not
    /// installed, the live API is a throwing stub and connecting surfaces
    /// `.notImplemented`.
    @State private var googleSheets: GoogleSheetsTarget
    /// Keeps a CSV copy in a folder the athlete picks (#23).
    @State private var csvAutoExport: CSVAutoExportTarget
    /// Keeps every auto-export target current.
    @State private var syncEngine: SyncEngine
    /// This Week Only: the lever and its staged draft.
    @State private var weekEdit: WeekEditSession
    /// Keeps the Today widget's snapshot current.
    @State private var todayWidget: TodayWidgetPublisher
    @Environment(\.scenePhase) private var scenePhase

    /// The coach conversation for this app session. App-scope so the transcript
    /// survives tab switches and navigation pops; deliberately not persisted,
    /// so it starts fresh on every launch.
    @State private var coachChat = CoachChatStore()

    /// Carries external launches — the widget's deep link and the Siri
    /// shortcuts — to the Home tab, which opens the coach chat. The shared
    /// instance because App Intents route through it from outside SwiftUI.
    @State private var coachLauncher = CoachLaunchRouter.shared

    /// Shared speech-to-text for the coach composer. The live service wraps
    /// SFSpeechRecognizer; under `-uiTestSeed` the stub keeps dictation
    /// deterministic and never presents a permission prompt.
    private let coachSpeech: CoachSpeechService = Self.makeSpeechForLaunch()

    init() {
        let isUITest = CommandLine.arguments.contains("-uiTestSeed")
        let health = LiveHealthKitImportService()
        healthKitImport = isUITest ? UITestFixtures.healthImportService : health
        // UI tests never touch HealthKit or post notifications.
        let watcher: HealthWorkoutWatcher
        if isUITest {
            let suite = "uiTest.healthWatcher"
            UserDefaults().removePersistentDomain(forName: suite)
            watcher = HealthWorkoutWatcher(
                observer: StubHealthWorkoutObserver(authorized: false),
                notifier: StubNewWorkoutNotifier(),
                defaults: UserDefaults(suiteName: suite) ?? .standard
            )
        } else {
            watcher = HealthWorkoutWatcher(observer: health, notifier: LiveNewWorkoutNotifier())
        }
        _healthWatcher = State(initialValue: watcher)

        let sheets = GoogleSheetsTarget(api: LiveGoogleSheetsAPI())
        _googleSheets = State(initialValue: sheets)
        // UI tests get a throwaway bookmark store so a folder picked on the
        // simulator never leaks into a test run.
        let csv = CSVAutoExportTarget(
            defaults: CommandLine.arguments.contains("-uiTestSeed")
                ? UserDefaults(suiteName: "uiTest.csvAutoExport") ?? .standard
                : .standard
        )
        _csvAutoExport = State(initialValue: csv)
        _syncEngine = State(initialValue: SyncEngine(targets: [sheets, csv]))
        // This Week Only's draft is this device's; UI tests start clean.
        let weekEditDefaults: UserDefaults
        if isUITest {
            UserDefaults().removePersistentDomain(forName: "uiTest.weekEdit")
            weekEditDefaults = UserDefaults(suiteName: "uiTest.weekEdit") ?? .standard
        } else {
            weekEditDefaults = .standard
        }
        _weekEdit = State(initialValue: WeekEditSession(defaults: weekEditDefaults))
        // UI test fixtures never reach the real widget.
        _todayWidget = State(initialValue: TodayWidgetPublisher(fileURL: isUITest ? nil : TodayWidgetStore.defaultURL))

        // When launched by the UI test harness with `-uiTestSeed`, replace any
        // existing workouts in the container with a deterministic fixture set.
        // This runs against the same `sharedModelContainer` the view hierarchy
        // will use (preview container when seeded — see makeContainerForLaunch).
        if CommandLine.arguments.contains("-uiTestSeed") {
            UITestFixtures.seed(into: sharedModelContainer)
            if CommandLine.arguments.contains(UITestFixtures.chartHistoryArgument) {
                UITestFixtures.seedChartHistory(into: sharedModelContainer)
            }
            if CommandLine.arguments.contains(UITestFixtures.phasedPlanArgument) {
                UITestFixtures.seedPhasedPlan(into: sharedModelContainer)
            }
            if CommandLine.arguments.contains(UITestFixtures.finishedPhasedPlanArgument) {
                UITestFixtures.seedPhasedPlan(into: sharedModelContainer, weeksAgo: 5)
            }
            if CommandLine.arguments.contains(UITestFixtures.steadyPlanAtPlanArgument) {
                UITestFixtures.seedSteadyPlanAtPlan(into: sharedModelContainer)
            }
            if CommandLine.arguments.contains(UITestFixtures.strengthPlanArgument) {
                UITestFixtures.seedStrengthPlan(into: sharedModelContainer)
            }
            if CommandLine.arguments.contains(UITestFixtures.sparseStrengthArgument) {
                UITestFixtures.seedSparseStrength(into: sharedModelContainer)
            }
            if CommandLine.arguments.contains(UITestFixtures.healthPlannedRunArgument) {
                UITestFixtures.seedHealthPlannedRun(into: sharedModelContainer)
            }
        }

        // Start watching at launch, not from a view: when iOS relaunches
        // Train in the background for a new workout, no scene connects, but
        // the observer query must be running to receive it.
        let container = sharedModelContainer
        Task { await watcher.start(container: container) }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.aiCoach, aiCoach)
                .environment(\.healthKitImport, healthKitImport)
                .environment(\.googleSheets, googleSheets)
                .environment(\.csvAutoExport, csvAutoExport)
                .environment(\.syncEngine, syncEngine)
                .environment(\.weekEdit, weekEdit)
                .environment(\.healthWatcher, healthWatcher)
                .environment(\.coachChat, coachChat)
                .environment(\.coachSpeech, coachSpeech)
                .environment(\.coachLauncher, coachLauncher)
                .task {
                    // Restore each target's state (Sheets silently restores
                    // a cached Google session) and start syncing on saves.
                    await syncEngine.attach(modelContainer: sharedModelContainer)
                }
                .task {
                    todayWidget.attach(modelContainer: sharedModelContainer)
                }
                .onChange(of: scenePhase) { _, phase in
                    // Foreground: the day may have turned or a sync landed.
                    // Background: catch a save still inside the debounce.
                    if phase == .active || phase == .background {
                        todayWidget.publish()
                    }
                }
                .onOpenURL { url in
                    // The Today widget opens Home.
                    if AppLink.isHome(url) {
                        PlanRouter.shared.openHome()
                        return
                    }
                    // The widget's `com.bradlet.train://coach…` links open
                    // the coach chat.
                    if let entry = CoachLaunchRoute.entry(from: url) {
                        coachLauncher.route(entry)
                        return
                    }
                    // A shared `.trainplan` file (Files, AirDrop, Messages)
                    // opens its import preview in the plan library.
                    if PlanFile.isPlanFile(url) {
                        PlanRouter.shared.openPlanFile(url)
                        return
                    }
                    #if canImport(GoogleSignIn)
                    // OAuth redirect callback. The reversed-client-ID URL
                    // scheme registered in Info.plist routes here after
                    // the user completes Google sign-in.
                    GIDSignIn.sharedInstance.handle(url)
                    #endif
                }
        }
        .modelContainer(sharedModelContainer)
    }

    /// Returns the coach service to inject, honoring the UI test harness.
    ///
    /// `-uiTestCoachNotDownloaded` yields a stub that reports its weights as
    /// missing, so tests can drive the pre-download call to action and the
    /// progress bar without any network use.
    private static func makeCoachForLaunch() -> AICoachService {
        let arguments = CommandLine.arguments
        if arguments.contains("-uiTestCoachNotDownloaded") {
            return StubAICoachService(isModelCached: false)
        }
        if arguments.contains("-uiTestSeed") {
            return StubAICoachService()
        }
        return MLXAICoachService()
    }

    /// Returns the speech service to inject, honoring the UI test harness.
    private static func makeSpeechForLaunch() -> CoachSpeechService {
        if CommandLine.arguments.contains("-uiTestSeed") {
            return StubCoachSpeechService()
        }
        return LiveCoachSpeechService()
    }

    /// Builds the model container to install into the view hierarchy.
    /// - Normally returns `ModelContainerFactory.makeContainer()` (on-disk + CloudKit).
    /// - When launched with `-uiTestSeed`, returns an in-memory preview container
    ///   so UI tests get a clean, deterministic state that never touches CloudKit.
    /// - Debug builds launched with `-initializeCloudKitSchema` first push the
    ///   full schema to CloudKit's development environment (#30).
    private static func makeContainerForLaunch() -> ModelContainer {
        if CommandLine.arguments.contains("-uiTestSeed") {
            return ModelContainerFactory.makePreviewContainer()
        }
        #if DEBUG
        if CommandLine.arguments.contains(ModelContainerFactory.initializeSchemaArgument) {
            do {
                try ModelContainerFactory.initializeCloudKitDevelopmentSchema()
                print("[CloudKitSchema] Development schema initialized.")
            } catch {
                print("[CloudKitSchema] Initialization failed: \(error)")
            }
        }
        #endif
        return ModelContainerFactory.makeContainer()
    }
}
