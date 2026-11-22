# Design system

PlateWise uses Material 3, Inter, Noto Sans Bengali fallback, and a warm canvas. The Today page gives the calorie range a single dark panel, followed by logging actions, water and the daily log. Decide shows the budget beside the options. Progress pairs intake with historical targets and includes a readable date list.

| Token | Hex | Use |
|---|---|---|
| Canvas | #F7F8F2 | Page, shell, sticky review action |
| Surface | #FFFFFF | Form controls and result cards |
| Ink | #192B23 | Headings and body |
| Muted ink | #4E6358 | Secondary and disclaimer |
| Forest | #245C43 | Primary button, active states |
| Deep green | #163D2D | Logo and daily estimate |
| Sage | #E5EDE0 | Tinted panels, tags |
| Lime | #E8F39D | Remaining estimate and progress ring on dark green |
| Hydration | #E8F3F6 / #23586D | Water panel and labels |
| Caution | #FFF2D9 / #714508 | Uncertainty and retryable errors |
| Destructive | #9D302B | Erase actions on light surface |
| Line | #DCE4D9 | Card separation and chart grid |

Use 4/8 px spacing increments, 20 px page insets, 16–22 px cards and 13 px buttons. Major screen headings use 34 px and body copy uses 14–16 px defaults. Tabular digits apply to the daily estimate. Controls keep native focus behavior and at least 48 px target intent. Text scales with the system. The review form scrolls above the keyboard, and Progress offers the day-by-day list at larger font sizes.

Confidence, ranking, errors and budget fit have text labels. A chart has a semantic description and date-level details. Main action transitions are short. The chart redraw uses zero duration and the editor respects reduced-motion preferences.

Required components are implemented under app/lib/core/widgets and their feature folders. PrimaryButton and SecondaryButton share labels and touch targets. MetricCard and CalorieSummary summarize records. MealListItem and FoodEstimateEditor support management. ConfidenceBadge, BudgetFitBadge, RankedMealCard and WaterQuickAdd express feature state. EmptyState, ErrorState, LoadingState, DisclaimerNotice and ConfirmationSheet are shared.

Reference review on 22 November used Oura's Today and Trends hierarchy, Material 3 documentation, and Flutter guidance on 48 px targets and text contrast. PlateWise uses its own palette, foods, layout and imagery. [Oura app](https://support.ouraring.com/hc/en-us/articles/360058599753-How-to-Use-the-Oura-App) · [Oura Trends](https://support.ouraring.com/hc/en-us/articles/360055983614-Using-Trends) · [Material 3](https://m3.material.io/) · [Flutter accessibility](https://docs.flutter.dev/ui/accessibility-and-internationalization/accessibility)

## Text contrast checks

| Foreground on background | WCAG contrast |
|---|---|
| Ink on canvas | 13.93:1 |
| Muted on canvas | 6.05:1 |
| Forest on sage | 6.52:1 |
| White button on forest | 7.82:1 |
| Lime at lightest hero stop | 7.18:1 |
| Secondary hero text at lightest stop | 7.14:1 |
| Hydration ink on tint | 6.91:1 |
| Alert text on amber | 7.41:1 |
| Destructive on white | 7.26:1 |

Disabled controls use Material 3 disabled-state styling. The border and grid tokens serve nontext separation. System focus, enabled and disabled button states were inspected in the Flutter web demo and widget tests.
