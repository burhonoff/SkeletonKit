# SkeletonKit

Skeleton-загрузка для UIKit одной строкой. Библиотека обходит subviews, берёт их реальные размеры и показывает на их месте анимированные блоки. Вёрстку менять не нужно.

- iOS 13+, Swift 5.9+ (Xcode 27 собирает приложения с минимальной версией не ниже iOS 15)
- только UIKit, без зависимостей
- без method swizzling и приватных API

## Установка

Swift Package Manager, `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/burhonoff/SkeletonKit.git", from: "2.4.0")
]
```

Или в Xcode: **File → Add Package Dependencies…**. Локальную папку можно добавить там же через **Add Local…**.

## Быстрый старт

```swift
import SkeletonKit

cardView.showSkeleton()

api.load { profile in
    cardView.configure(with: profile)
    cardView.hideSkeleton(animated: true)
}
```

Список:

```swift
tableView.showSkeleton(cell: UserCell.self, count: 8)

api.loadUsers { users in
    self.users = users
    tableView.hideSkeleton()   // вернёт dataSource и delegate и вызовет reloadData()
}
```

`UICollectionView` работает так же. Класс ячейки регистрировать для скелетона не нужно.

Список с секциями: 3 секции, в каждой заголовок и 3 строки.

```swift
tableView.showSkeleton(sections: 3, header: DateHeader.self, cell: UserCell.self, rows: 3)
```

`header` можно не указывать. Для таблицы это наследник `UITableViewHeaderFooterView`, для коллекции наследник `UICollectionReusableView`, а вместо `rows` там `items`.

## Настройка

Отдельная view, до вызова `showSkeleton()`:

```swift
label.skeleton.lines = 2             // 0 (по умолчанию): по высоте и шрифту
label.skeleton.lastLineWidth = 0.6   // доля ширины, 0...1
avatar.skeleton.shape = .circle      // .automatic, .rect, .rounded(CGFloat), .circle
badge.skeleton.isIgnored = true      // view и её subviews остаются видимыми и нажимаются
```

Карточка одним блоком. Если задать форму контейнеру, он закроется целиком, а блоков для вложенных view не будет:

```swift
cardView.skeleton.shape = .rounded(16)
```

С `.automatic` (по умолчанию) контейнер обходится как обычно. Scroll view, таблицы и коллекции всегда остаются контейнерами.

Все скелетоны:

```swift
Skeleton.appearance.baseColor = .systemGray5
Skeleton.appearance.highlightColor = .systemGray6
Skeleton.appearance.cornerRadius = 6
Skeleton.appearance.lineSpacing = 8
Skeleton.appearance.animation = .shimmer(duration: 1.4) // .pulse(duration:), .none, .custom(...)
```

Направление блика:

```swift
Skeleton.appearance.animation = .shimmer(duration: 1.4, direction: .topToBottom)
```

- `.leadingToTrailing` (по умолчанию): по направлению чтения, в RTL справа налево
- `.leftToRight`, `.rightToLeft`, `.topToBottom`, `.bottomToTop`: не зависят от RTL
- `.topLeftToBottomRight`, `.topRightToBottomLeft`, `.bottomLeftToTopRight`, `.bottomRightToTopLeft`: по диагонали

`highlightColor` не должен совпадать с фоном под блоками. `systemGray6` по умолчанию равен `secondarySystemBackground` в светлой теме, поэтому для карточек с таким фоном возьмите цвета темнее, например `.systemGray4` и `.systemGray5`.

Настройки читаются в момент `showSkeleton()`. Повторный вызов применит новые значения и пересчитает блоки.

Своя анимация:

```swift
final class BlinkAnimator: SkeletonAnimator {
    func start(on layer: CAGradientLayer, isRightToLeft: Bool) {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 1
        animation.toValue = 0
        animation.duration = 0.5
        animation.autoreverses = true
        animation.repeatCount = .infinity
        layer.add(animation, forKey: "blink")
    }

    func stop(on layer: CAGradientLayer) {
        layer.removeAnimation(forKey: "blink")
    }
}

Skeleton.appearance.animation = .custom(BlinkAnimator())
```

## Как это работает

- Найденные элементы получают `alpha = 0`. Фон контейнеров остаётся видимым.
- В пустые `UILabel` на время показа подставляются неразрывные пробелы: иначе высота label равна нулю и строки накладываются друг на друга.
- При скрытии возвращаются исходные значения. Если приложение само изменило `alpha`, `text`, `dataSource` или `delegate` во время показа, его значение сохраняется.
- Если скелетон показан на одиночном label или картинке, overlay добавляется в её superview.
- Overlay перехватывает касания. Исключение — view с `isIgnored`, кроме тех, что лежат в ячейках и заголовках секций.
- Если у вложенной view есть свой скелетон, внешний её не трогает. Каждый скрывается отдельно.

## Ограничения

- **Обновления списка во время показа.** `insertRows`, `performBatchUpdates` и `apply(_:)` у diffable data source приведут к ошибке несовпадения числа строк. Сначала вызовите `hideSkeleton()`.
- **Размеры из delegate.** `heightForRowAt`, `heightForHeaderInSection`, `sizeForItemAt` и `referenceSizeForHeaderInSection` во время показа не вызываются. Используйте self-sizing, `rowHeight`, `sectionHeaderHeight`, `itemSize` или `headerReferenceSize`.
- **Секции.** Во всех секциях одинаковое число строк, один класс ячейки и один класс заголовка. Заголовки из `viewForHeaderInSection` и футеры секций не показываются.
- **Поиск содержимого.** View с собственным `draw(_:)` или sublayers без `backgroundColor` не распознаётся и остаётся видимой. Задайте ей `skeleton.shape`. `UISwitch`, `UISlider` и другие составные системные контролы могут дать неточные блоки. Задайте им `isHidden` или `isIgnored`.
- **Изменения вёрстки во время показа.** Блоки пересчитываются при изменении размеров корневой view, повороте, Dynamic Type и прокрутке корневого списка. Если меняется только внутренняя вёрстка или прокручивается вложенный scroll view, вызовите `showSkeleton()` ещё раз.
- **Ручная раскладка.** Overlay добавляется в корневую view. Если её `layoutSubviews` расставляет все `subviews` подряд, он займёт место среди них. Вызовите `showSkeleton()` у её superview.
- **`alpha = 0`, заданная приложением во время показа,** неотличима от значения библиотеки и будет сброшена. Используйте `isHidden`.
- Не поддерживаются SwiftUI, ячейки из xib и storyboard, Objective-C.

## Изменения

Список изменений по версиям — в [CHANGELOG.md](CHANGELOG.md).

## Переход с 1.x на 2.0.0

В версии 2.0.0 у `Skeleton.Animation.shimmer` появился второй параметр, `direction`. Вызовы `.shimmer(duration:)` менять не нужно. Если вы сами разбираете `Skeleton.Animation` через `switch`, обновите шаблон, иначе код может не собраться:

```swift
case .shimmer(let duration):                // было
case .shimmer(let duration, let direction): // стало
```

## Пример

Откройте `Example/SkeletonKitExample.xcodeproj`: карточка профиля и таблица, загрузка имитируется задержкой 2 секунды. Проект создан XcodeGen из `Example/project.yml`.

## Тесты

```bash
xcodebuild test -scheme SkeletonKit -destination 'platform=iOS Simulator,name=<имя симулятора>'
```

## Лицензия

MIT, см. [LICENSE](LICENSE).
