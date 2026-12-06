# ``WestronContract``

<!-- Generated from spec/components by `tools/westron generate`. Do not edit: change the source and generate again
(decisions/0021). -->

The option enums of westron's component contracts, for a product's shared code: its models keep these values, never a
size, a color or a font.

It imports nothing, not even Foundation, so it builds wherever a product's shared code does, for WebAssembly and Linux
too. `WestronUI` re-exports it, so a view sees the same types; each component's article, with what its options mean, is
in WestronUI's documentation.

## Topics

### Button

- ``ButtonVariant``
- ``ButtonSize``

### Checkbox

- ``CheckboxVariant``

### Chip

- ``ChipVariant``

### Disclosure

- ``DisclosureVariant``

### ListRow

- ``ListRowInsertionEdge``

### Rule

- ``RuleAxis``
- ``RulePurpose``

### Surface

- ``SurfaceVariant``

### TextField

- ``TextFieldVariant``
- ``TextFieldSize``
