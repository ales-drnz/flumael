import CarPlay

/// One list of the car: a tab, or what is opened from one. Its template keeps
/// it (`userInfo`), so it ends with that.
@MainActor
final class CarPlayList {
  let item: CarPlayLibrary.Item
  private weak var template: CPListTemplate?
  private weak var scene: CarPlayScene?

  private var shown: CarPlayLibrary.Answer?
  /// The most rows the car took when `shown` was made: it can change on the road.
  private var limit = 0

  private var rows: [(id: String, row: CPListItem)] = []
  private var reading: Task<Void, Never>?
  private var again = false

  private struct Wanted {
    let art: String
    let side: CGFloat
    let put: (UIImage) -> Void
  }

  /// The covers still to come, from the top.
  private var wanted: [Wanted] = []
  private var lanes = 0

  static func template(for item: CarPlayLibrary.Item, in scene: CarPlayScene) -> CPListTemplate {
    let template = CPListTemplate(title: item.title, sections: [])
    if #available(iOS 18.4, *) { template.showsSpinnerWhileEmpty = true }
    template.userInfo = CarPlayList(item, template: template, scene: scene)
    return template
  }

  private init(_ item: CarPlayLibrary.Item, template: CPListTemplate, scene: CarPlayScene) {
    self.item = item
    self.template = template
    self.scene = scene
  }

  /// Ends when what is shown is what Dart has now.
  func read() async {
    again = true
    if reading == nil {
      reading = Task {
        while again {
          again = false
          let limit = min(100, Int(CPListTemplate.maximumItemCount))
          let answer = await CarPlayLibrary.children(of: item.id, limit: limit)
          show(answer ?? shown ?? .init(items: [], note: nil), limit: limit)
        }
        reading = nil
      }
    }
    await reading?.value
  }

  /// Marks the song that plays.
  func mark() {
    let playing = CarPlayLibrary.song.playingId
    for (id, row) in rows where row.isPlaying != (id == playing) {
      row.isPlaying = id == playing
    }
  }

  private func show(_ answer: CarPlayLibrary.Answer, limit: Int) {
    guard let template = template, answer != shown || limit != self.limit else { return }
    shown = answer
    self.limit = limit
    rows = []
    wanted = []
    if #available(iOS 18.4, *) { template.showsSpinnerWhileEmpty = false }
    template.emptyViewTitleVariants = answer.note.map { [$0] } ?? []
    template.updateSections(sections(of: answer.items))
    mark()
    while lanes < 4 && !wanted.isEmpty { fetchCovers() }
  }

  private func sections(of items: [CarPlayLibrary.Item]) -> [CPListSection] {
    var groups: [[CarPlayLibrary.Item]] = []
    for item in items {
      if let last = groups.last?.last, last.section == item.section, last.isGrid == item.isGrid {
        groups[groups.count - 1].append(item)
      } else {
        groups.append([item])
      }
    }
    // What is past the car's limits is thrown away: rather one long section.
    if groups.count > Int(CPListTemplate.maximumSectionCount) {
      return [CPListSection(items: items.map(row))]
    }
    return groups.map { group in
      let heading = group[0].section
      if #available(iOS 26.0, *), group[0].isGrid {
        return CPListSection(items: grid(group, heading: heading))
      }
      // A letter stands at the side too, to jump to.
      let letter = heading?.count == 1 ? heading : nil
      return CPListSection(items: group.map(row), header: heading, sectionIndexTitle: letter)
    }
  }

  private func row(_ item: CarPlayLibrary.Item) -> CPListItem {
    let side = CPListItem.maximumImageSize.width
    let row = CPListItem(
      text: item.title,
      detailText: item.subtitle,
      image: CarPlayCovers.blank(item.icon ?? self.item.icon, side: side, scale: scale),
      accessoryImage: nil,
      accessoryType: item.isList ? .disclosureIndicator : .none
    )
    row.playingIndicatorLocation = .trailing
    row.handler = { [weak self] _, done in self?.choose(item, done) ?? done() }
    if let art = item.art {
      wanted.append(Wanted(art: art, side: side) { [weak row] in row?.setImage($0) })
    }
    rows.append((item.id, row))
    return row
  }

  /// Covers side by side, on as many lines as they take.
  @available(iOS 26.0, *)
  private func grid(
    _ items: [CarPlayLibrary.Item], heading: String?
  ) -> [CPListImageRowItem] {
    let most = max(1, Int(CPMaximumNumberOfGridImages))
    let side = CPListImageRowItemRowElement.maximumImageSize.width
    return stride(from: 0, to: items.count, by: most).map { start in
      let part = Array(items[start..<min(start + most, items.count)])
      let covers = part.map { item in
        let cover = CPListImageRowItemRowElement(
          image: CarPlayCovers.blank(item.icon, side: side, scale: scale),
          title: item.title,
          subtitle: nil
        )
        if let art = item.art {
          wanted.append(Wanted(art: art, side: side) { [weak cover] in cover?.image = $0 })
        }
        return cover
      }
      let line = CPListImageRowItem(
        text: start == 0 ? heading : nil, elements: covers, allowsMultipleLines: true)
      line.listImageRowHandler = { [weak self] _, index, done in
        guard let self = self, part.indices.contains(index) else { return done() }
        self.choose(part[index], done)
      }
      // The heading itself leads nowhere.
      line.handler = { _, done in done() }
      return line
    }
  }

  /// The car turns a wheel on the row until `done`.
  private func choose(_ item: CarPlayLibrary.Item, _ done: @escaping () -> Void) {
    Task {
      await scene?.choose(item)
      done()
    }
  }

  private var scale: CGFloat { scene?.scale ?? 2 }

  /// A lane takes the next until there is none.
  private func fetchCovers() {
    lanes += 1
    Task { [weak self] in
      while let next = self?.nextWanted(), let scale = self?.scale {
        if let image = await CarPlayCovers.cover(next.art, side: next.side, scale: scale) {
          next.put(image)
        }
      }
      self?.lanes -= 1
    }
  }

  private func nextWanted() -> Wanted? {
    wanted.isEmpty ? nil : wanted.removeFirst()
  }
}
