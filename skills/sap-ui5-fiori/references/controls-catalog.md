# UI5 Controls Catalog

Which UI5 control to use when. If a Fiori elements floorplan fits, use it before building a freestyle view.

## Tables and Lists

| Need | Control | Notes |
|------|---------|-------|
| Business list on any device | `sap.m.Table` | Responsive; columns can move into a pop-in on small screens |
| Large data set on desktop | `sap.ui.table.Table` | Virtualizes rows; not for phones |
| Hierarchy | `sap.ui.table.TreeTable` | Desktop; `sap.m.Tree` for simple, small trees |
| Simple list or navigation | `sap.m.List` | With `StandardListItem` or `ObjectListItem` |
| Table with built-in personalization | `sap.ui.mdc.Table` | Needs a delegate; used by Fiori elements for OData v4 |
| Annotation-driven table, OData v2 | `sap.ui.comp.smarttable.SmartTable` | SAPUI5 only, not in OpenUI5 |
| Annotation-driven table, OData v4 | `sap.fe.macros.Table` | Fiori elements building block |

## Input

| Need | Control | Notes |
|------|---------|-------|
| Short text | `sap.m.Input` | Add `showValueHelp` or suggestions for lookups |
| Long text | `sap.m.TextArea` | Set `maxLength` with `showExceededText` |
| Number with steps | `sap.m.StepInput` | For small ranges |
| One of a few options (2–4) | `sap.m.RadioButtonGroup` or `sap.m.SegmentedButton` | All options stay visible |
| One of a short fixed list | `sap.m.Select` | No free typing |
| One of a longer list | `sap.m.ComboBox` | Filters while typing |
| Several of a list | `sap.m.MultiComboBox` | Shows tokens |
| Several from a large set | `sap.m.MultiInput` | With a value help dialog |
| Yes/no, saved with the form | `sap.m.CheckBox` | |
| On/off, effective at once | `sap.m.Switch` | |
| Date or date range | `sap.m.DatePicker`, `sap.m.DateRangeSelection` | |
| Date with time | `sap.m.DateTimePicker` | |
| File upload | `sap.m.plugins.UploadSetwithTable` | SAPUI5; plugin for a table, replaces the deprecated `UploadSet`; `sap.ui.unified.FileUploader` for a single file |
| Search | `sap.m.SearchField` | Handle `search`, and `liveChange` only for local data |

## Page Structure

| Need | Control | Notes |
|------|---------|-------|
| List or object page with a collapsing header | `sap.f.DynamicPage` | Default for freestyle Fiori pages |
| Object page with sections | `sap.uxap.ObjectPageLayout` | Anchor bar navigation |
| List-detail side by side | `sap.f.FlexibleColumnLayout` | Up to three columns |
| Simple page | `sap.m.Page` | |
| Filter area | `sap.ui.comp.filterbar.FilterBar` | SAPUI5; `sap.ui.mdc.FilterBar` for MDC |
| Tabs | `sap.m.IconTabBar` | |
| Guided steps | `sap.m.Wizard` | For 3–8 steps |
| Form | `sap.ui.layout.form.SimpleForm` | `Form` when you need full control over the structure |
| Responsive grid | `sap.ui.layout.Grid`, `sap.f.GridContainer` | `GridContainer` for cards and tiles |
| Basic alignment | `sap.m.VBox`, `sap.m.HBox` | |

## Actions and Navigation

| Need | Control | Notes |
|------|---------|-------|
| Action | `sap.m.Button` | One `Emphasized` button per page |
| Several related actions | `sap.m.MenuButton` | |
| Action bar | `sap.m.OverflowToolbar` | Moves actions into an overflow menu |
| Navigation in text | `sap.m.Link` | Not for actions that change data |

## Messages and Feedback

| Need | Control | Notes |
|------|---------|-------|
| Short success message | `sap.m.MessageToast` | Disappears by itself; never use for errors |
| Error or confirmation that blocks | `sap.m.MessageBox` | |
| Message inside the page | `sap.m.MessageStrip` | |
| Several validation messages | `sap.m.MessagePopover` | With the message model |
| Empty or error state | `sap.m.IllustratedMessage` | |
| Loading | `busy` property on the control | `sap.m.BusyDialog` only when the whole app must wait |
| Extra input in context | `sap.m.Dialog`, `sap.m.Popover` | `Popover` for short, non-blocking content |

## Display

| Need | Control | Notes |
|------|---------|-------|
| Semantic status | `sap.m.ObjectStatus` | Use `state`, not custom colors |
| Amount with unit | `sap.m.ObjectNumber` | Format with `sap.ui.model.type.Currency` |
| Label and value | `sap.m.Label` with `sap.m.Text` | Connect inputs with `labelFor` |
| Person or object image | `sap.m.Avatar` | |
| Progress | `sap.m.ProgressIndicator` | |
| Chart | `sap.viz.ui5.controls.VizFrame` | SAPUI5; `sap.suite.ui.microchart` for small charts |

## Choosing Quickly

- **Phone support needed?** Use `sap.m.Table`, not `sap.ui.table.Table`.
- **OpenUI5 only?** Avoid `sap.ui.comp`, `sap.fe`, `sap.viz`, and `sap.suite`; they ship only with SAPUI5.
- **New development?** Do not use `sap.ui.commons`, which is deprecated.
- **New library in use?** Add it to `sap.ui5.dependencies.libs` in `manifest.json`.
