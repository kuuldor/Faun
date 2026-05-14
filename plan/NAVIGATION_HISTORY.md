# Navigation State Preservation — Superseded Plan

This plan is retained for historical context only. The app no longer uses a manual
`navigationHistory[]` array or serialized `historyState` objects to restore pages.

## Current Approach

Navigation now uses `StackView.push()` / `StackView.pop()` with immediate
transitions. User-visible navigation pushes a new page so the previous QML page
instance remains alive on the stack. When Back is pressed, `StackView.pop()`
reveals that same instance, preserving local page state naturally:

- selected tab
- filter and sort selection
- folder drill-down breadcrumbs
- grid/list view mode
- vertical and horizontal scroll positions
- page-local expansion/toggle state

`DetailRouterPage` is the only intentional replace case. It is a temporary loader
that fetches metadata for an item key, determines the real page type, and then
replaces only itself with the resolved typed detail page:

```qml
stackView.push(detailRouterPage, { ratingKey: key }, StackView.Immediate)
// later, after route resolution:
stackView.replace(stackView.currentItem, movieDetailPage, { ratingKey: key }, StackView.Immediate)
```

This keeps the stack shape clean:

```text
SectionDetailPage -> MovieDetailPage
```

instead of leaving a temporary loading/router page in the back stack.

## Back Behavior

`goBack()` first gives the current page a chance to handle local back behavior.
For example, `SectionDetailPage.handleBack()` navigates up one folder when the
library is in folder view. If the page does not handle Back, the app pops one
StackView entry.

Selecting a new library clears the stack and pushes that library page as the new
root. This intentionally prevents Back from crossing into the previous library's
navigation path.

## Data Refresh Rules

Because pages remain alive, preserved list pages such as `SectionDetailPage`,
`HubDetailPage`, and `SearchPage` are not refetched on Back. Refetching their
models can reset scroll positions, especially when non-default filter or sort
options are active.

Some detail pages still reload keyed data when they are revealed because they
bind to shared `AppState` JSON fields. A future improvement would be to snapshot
loaded detail data per page instance so even those refetches are unnecessary.

## Original Serialized-State Plan

The original plan below proposed enriching manual history entries with
`historyState`, `savePageState()`, and restore timers. That approach was not
implemented because keeping QML page instances alive through `push()` / `pop()`
is simpler and preserves more state with less custom restoration logic.
