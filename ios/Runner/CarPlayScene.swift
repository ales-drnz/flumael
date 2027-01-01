import CarPlay

/// The app on a car's screen. Tabs, lists and words are Dart's
/// (`CarPlayLibrary`); the car may be what started the app, with no window
/// (`PlayerStart`).
@MainActor
class CarPlayScene: NSObject, CPTemplateApplicationSceneDelegate {
  private var interface: CPInterfaceController?
  private var limits: CPSessionConfiguration?

  /// Nil while there is nothing to choose from.
  private var tabs: CPTabBarTemplate?
  private var tabItems: [CarPlayLibrary.Item] = []

  /// What stands in place of the tabs: empty while it is not known.
  private var note = ""

  private var reading = false
  private var again = false

  var scale: CGFloat { max(2, interface?.carTraitCollection.displayScale ?? 2) }

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didConnect interfaceController: CPInterfaceController
  ) {
    interface = interfaceController
    interfaceController.delegate = self
    limits = CPSessionConfiguration(delegate: self)
    CarPlayLibrary.scene = self
    CarPlayPlayer.show()
    wait(saying: "")
    PlayerStart.carCame()
    if CarPlayLibrary.listening { changed(CarPlayLibrary.root) }
  }

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didDisconnectInterfaceController interfaceController: CPInterfaceController
  ) {
    interface = nil
    limits = nil
    tabs = nil
    tabItems = []
    PlayerStart.carLeft()
  }

  /// A list should be read again, if it is there.
  func changed(_ id: String) {
    if id == CarPlayLibrary.root {
      CarPlayPlayer.show()
      again = true
      if !reading { Task { await readTabs() } }
      return
    }
    for list in lists where list.item.id == id { Task { await list.read() } }
  }

  func songChanged() {
    CarPlayPlayer.show()
    lists.forEach { $0.mark() }
  }

  /// Opens it or plays it, unless the driver has gone elsewhere meanwhile.
  /// A cover of the grid, a mix, plays at once: no second look at the screen.
  func choose(_ item: CarPlayLibrary.Item) async {
    let place = self.place
    if item.isList && !item.isGrid {
      let template = CarPlayList.template(for: item, in: self)
      await (template.userInfo as? CarPlayList)?.read()
      if place == self.place { push(template) }
      return
    }
    let (started, problem) = await CarPlayLibrary.play(item.id)
    guard place == self.place else { return }
    if started {
      push(CPNowPlayingTemplate.shared)
    } else if let problem = problem {
      say(problem)
    }
  }

  // MARK: -

  private var lists: [CarPlayList] {
    ((tabs?.templates ?? []) + (interface?.templates ?? []))
      .compactMap { $0.userInfo as? CarPlayList }
  }

  /// What the driver looks at.
  private var place: [ObjectIdentifier] {
    [interface?.presentedTemplate, interface?.topTemplate, tabs?.selectedTemplate]
      .compactMap { $0.map(ObjectIdentifier.init) }
  }

  private func readTabs() async {
    reading = true
    defer { reading = false }
    while again {
      again = false
      let most = Int(CPTabBarTemplate.maximumTabCount)
      let answer = await CarPlayLibrary.children(of: CarPlayLibrary.root, limit: most)
      guard interface != nil else { return }
      if let answer = answer { show(Array(answer.items.prefix(most)), note: answer.note) }
    }
  }

  private func show(_ items: [CarPlayLibrary.Item], note: String?) {
    if items.isEmpty {
      if tabs != nil || note != self.note { wait(saying: note ?? "") }
      return
    }
    guard items != tabItems else { return }
    let before = tabs?.templates ?? []
    var new: [CPListTemplate] = []
    let templates = items.map { item -> CPTemplate in
      if let same = before.first(where: { ($0.userInfo as? CarPlayList)?.item == item }) {
        return same
      }
      let template = CarPlayList.template(for: item, in: self)
      template.tabTitle = item.title
      template.tabImage = CarPlayCovers.symbol(item.icon)
      new.append(template)
      return template
    }
    tabItems = items
    if let tabs = tabs {
      tabs.updateTemplates(templates)
      // Another server: what was open is not of it.
      if new.count == templates.count {
        interface?.popToRootTemplate(animated: false, completion: nil)
      }
    } else {
      let tabs = CPTabBarTemplate(templates: templates)
      self.tabs = tabs
      interface?.setRootTemplate(tabs, animated: false, completion: nil)
    }
    for template in new {
      Task { await (template.userInfo as? CarPlayList)?.read() }
    }
  }

  /// In place of the tabs: a wheel, or why there are none.
  private func wait(saying note: String) {
    let template = CPListTemplate(title: "Flumael", sections: [])
    if !note.isEmpty {
      template.emptyViewTitleVariants = [note]
    } else if #available(iOS 18.4, *) {
      template.showsSpinnerWhileEmpty = true
    }
    self.note = note
    tabs = nil
    tabItems = []
    interface?.setRootTemplate(template, animated: false, completion: nil)
  }

  private func push(_ template: CPTemplate) {
    guard let interface = interface, interface.topTemplate !== template else { return }
    if interface.templates.contains(template) {
      interface.pop(to: template, animated: true, completion: nil)
    } else {
      interface.pushTemplate(template, animated: true, completion: nil)
    }
  }

  private func say(_ problem: String) {
    guard let interface = interface, interface.presentedTemplate == nil else { return }
    let alert = CPAlertTemplate(
      titleVariants: [problem],
      actions: [
        CPAlertAction(title: "OK", style: .cancel) { [weak interface] _ in
          interface?.dismissTemplate(animated: true, completion: nil)
        }
      ]
    )
    interface.presentTemplate(alert, animated: true, completion: nil)
  }
}

extension CarPlayScene: CPInterfaceControllerDelegate {
  func templateWillAppear(_ aTemplate: CPTemplate, animated: Bool) {
    if aTemplate is CPNowPlayingTemplate { CarPlayPlayer.show() }
  }
}

extension CarPlayScene: CPSessionConfigurationDelegate {
  /// Some cars take fewer rows while they move.
  func sessionConfiguration(
    _ sessionConfiguration: CPSessionConfiguration,
    limitedUserInterfacesChanged limitedUserInterfaces: CPLimitableUserInterface
  ) {
    for list in lists { Task { await list.read() } }
  }
}
