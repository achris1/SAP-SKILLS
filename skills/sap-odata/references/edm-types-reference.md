# EDM Types Reference

Entity Data Model (EDM) primitive types with their URL literals, JSON format, and facets in OData v2 and v4.

## Primitive Types

| Type | v2 | v4 | Typical ABAP type | Typical CDS (CAP) type |
|------|----|----|-------------------|------------------------|
| `Edm.String` | ✅ | ✅ | `CHAR`, `STRING`, `NUMC` | `String` |
| `Edm.Boolean` | ✅ | ✅ | `abap_bool` | `Boolean` |
| `Edm.Byte` | ✅ | ✅ | `INT1` | `UInt8` |
| `Edm.SByte` | ✅ | ✅ | — | — |
| `Edm.Int16` | ✅ | ✅ | `INT2` | `Int16` |
| `Edm.Int32` | ✅ | ✅ | `INT4` | `Integer` |
| `Edm.Int64` | ✅ | ✅ | `INT8` | `Integer64` |
| `Edm.Decimal` | ✅ | ✅ | `DEC`, `CURR`, `QUAN` | `Decimal` |
| `Edm.Double` | ✅ | ✅ | `FLTP` | `Double` |
| `Edm.Single` | ✅ | ✅ | — | — |
| `Edm.Guid` | ✅ | ✅ | `RAW(16)` | `UUID` |
| `Edm.Binary` | ✅ | ✅ | `XSTRING` | `Binary` |
| `Edm.DateTime` | ✅ | — | `DATS`, `TIMESTAMP` | — |
| `Edm.DateTimeOffset` | ✅ | ✅ | `TIMESTAMPL`, `UTCLONG` | `DateTime`, `Timestamp` |
| `Edm.Time` | ✅ | — | `TIMS` | — |
| `Edm.Date` | — | ✅ | `DATS` | `Date` |
| `Edm.TimeOfDay` | — | ✅ | `TIMS` | `Time` |
| `Edm.Duration` | — | ✅ | — | — |
| `Edm.Stream` | — | ✅ | `XSTRING` | `LargeBinary` with `@Core.MediaType` |
| `Edm.Geography*`, `Edm.Geometry*` | — | ✅ | — | — |

## URL Literals

Use these forms in `$filter` and in key predicates.

| Type | v2 literal | v4 literal |
|------|------------|------------|
| `Edm.String` | `'O''Neil'` | `'O''Neil'` |
| `Edm.Boolean` | `true` | `true` |
| `Edm.Int32` | `42` | `42` |
| `Edm.Int64` | `42L` | `42` |
| `Edm.Decimal` | `19.99M` | `19.99` |
| `Edm.Double` | `1.5d` | `1.5` |
| `Edm.Single` | `1.5f` | `1.5` |
| `Edm.Guid` | `guid'0050568d-…'` | `0050568d-…` |
| `Edm.Binary` | `X'23AB'` or `binary'23AB'` | `binary'T0RhdGE'` (base64url) |
| `Edm.DateTime` | `datetime'2026-04-08T12:30:00'` | — |
| `Edm.DateTimeOffset` | `datetimeoffset'2026-04-08T12:30:00Z'` | `2026-04-08T12:30:00Z` |
| `Edm.Time` | `time'PT12H30M'` | — |
| `Edm.Date` | — | `2026-04-08` |
| `Edm.TimeOfDay` | — | `12:30:00` |
| `Edm.Duration` | — | `duration'PT12H30M'` |
| Enumeration | — | `MyService.Status'Open'` |

Escape a single quote by doubling it, then URL-encode the whole value.

## JSON Payload Format

| Type | v2 JSON | v4 JSON |
|------|---------|---------|
| `Edm.Int64` | `"42"` | `42` |
| `Edm.Decimal` | `"19.99"` | `19.99` |
| `Edm.DateTime` | `"/Date(1775651400000)/"` | — |
| `Edm.DateTimeOffset` | `"/Date(1775651400000+0000)/"` | `"2026-04-08T12:30:00Z"` |
| `Edm.Time` | `"PT12H30M00S"` | — |
| `Edm.Date` | — | `"2026-04-08"` |
| `Edm.TimeOfDay` | — | `"12:30:00"` |
| `Edm.Binary` | base64 | base64url |

**Precision in v4:** JavaScript loses precision on large `Int64` and `Decimal` numbers. Send `Accept: application/json;IEEE754Compatible=true` to receive both types as strings.

## Facets

| Facet | Applies to | Meaning |
|-------|-----------|---------|
| `Nullable` | All | `false` makes the property mandatory; the default is `true` |
| `MaxLength` | String, Binary, Stream | Maximum length; `max` is allowed in v4 |
| `Precision` | Decimal, temporal types | Total digits, or fractional-second digits for temporal types |
| `Scale` | Decimal | Digits after the decimal point; v4 also allows `variable` |
| `Unicode` | String | `false` limits the value to ASCII |
| `SRID` | Geo types (v4) | Spatial reference system |
| `FixedLength`, `Collation` | String (v2) | Not available in v4 |

```xml
<Property Name="Price" Type="Edm.Decimal" Precision="15" Scale="2" Nullable="false"/>
<Property Name="Currency" Type="Edm.String" MaxLength="3"/>
```

## Structured and Collection Types

| Type | v2 | v4 | Example |
|------|----|----|---------|
| Complex type | ✅ | ✅ | `Address` with `Street`, `City` |
| Collection of primitives | — | ✅ | `Collection(Edm.String)` |
| Collection of complex types | — | ✅ | `Collection(MyService.Address)` |
| Enumeration type | — | ✅ | `<EnumType Name="Status">` |
| Type definition | — | ✅ | `<TypeDefinition Name="Amount" UnderlyingType="Edm.Decimal"/>` |

## Common Mistakes

| Symptom | Cause | Fix |
|---------|-------|-----|
| `400` on a date filter in v4 | v2 literal `datetime'…'` | Use the bare ISO value |
| `400` on a GUID key in v4 | v2 prefix `guid'…'` | Remove the prefix and quotes |
| `400` on a decimal filter in v2 | Missing `M` suffix | Write `19.99M` |
| Date shifts by one day in UI5 v2 | Date sent as local midnight | Set `sap:display-format="Date"` and use a UTC date type |
| Value rejected on create | Longer than `MaxLength`, or exceeds `Precision`/`Scale` | Read the facets in `$metadata` and validate in the client |
