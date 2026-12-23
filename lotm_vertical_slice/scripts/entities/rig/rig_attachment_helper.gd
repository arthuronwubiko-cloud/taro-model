class_name RigAttachmentHelper
extends RefCounted

## Extracted BoneAttachment3D lifecycle helper from humanoid_rig.gd (F2 + F12 strangler split).
## Ensures attachments parent to their Skeleton3D before bone binding and clear stale indices
## while detached so `skeleton_updated` connects cleanly once with zero engine errors.


static func make_attachment(skeleton: Skeleton3D, att_name: String, bone_name: String, canonical_map: Dictionary) -> BoneAttachment3D:
	var att := BoneAttachment3D.new()
	att.name = att_name
	canonical_map[att] = bone_name
	skeleton.add_child(att)
	att.bone_name = bone_name
	return att


static func reparent_attachment(att: BoneAttachment3D, target_skel: Skeleton3D, target_bone: String) -> void:
	if att == null or target_skel == null:
		return
	if att.get_parent():
		att.get_parent().remove_child(att)
	if att.use_external_skeleton:
		att.use_external_skeleton = false
	att.bone_idx = -1
	att.bone_name = target_bone
	target_skel.add_child(att)
