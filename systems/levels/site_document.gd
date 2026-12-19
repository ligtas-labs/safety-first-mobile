class_name SiteDocument
extends Resource
## Reusable compliance document file stored in the Site Office Folder.
## Trainees collect the folder at the Site Office window and flip pages anytime.

@export var record_id: String = "log"
@export var doc_code: String = "DOC-01"
@export var title: String = "Site Daily Induction Log"
@export var category: String = "SITE OFFICE FILE"
@export_multiline var summary: String = ""
@export var compliance_notes: PackedStringArray = PackedStringArray()
@export var attachment_texture: Texture2D
@export var reassessment_texture: Texture2D
@export_multiline var reassessment_note: String = ""
