#!/usr/bin/env python3
"""Generate Metadata.appintents (extract.actionsdata + version.json) for xtool builds on Linux.

Reads compiler-emitted `.swiftconstvalues` files (preferring OutputFileMap.json paths to
avoid stale files), verifies every indexed mangled Swift type name against the compiled
widget extension binary using `llvm-nm`, and emits an Xcode 27.2 (27B52) compatible
`Widgets/Metadata.appintents` bundle for `Recon_Bolt_Widgets.appex`.
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Any

TOOLS_VERSION = "27B52"
VERSION_JSON_SCHEMA = "3.0"
ACTIONSDATA_VERSION = 1
SHORTCUT_TILE_COLOR = 14

PLATFORM_MAP = {
	"iOS": "LNPlatformNameIOS",
	"macOS": "LNPlatformNameMACOS",
	"tvOS": "LNPlatformNameTVOS",
	"watchOS": "LNPlatformNameWATCHOS",
	"visionOS": "LNPlatformNameVISIONOS",
}

EMPTY_SYSTEM_PROTOCOLS: list[tuple[str, str]] = [
	("AppIntents.ControlConfigurationIntent", "com.apple.link.systemProtocol.ControlConfiguration"),
	("AppIntents.SetValueIntent", "com.apple.link.systemProtocol.SetValue"),
	("AppIntents.WidgetConfigurationIntent", "com.apple.link.systemProtocol.WidgetConfiguration"),
	("AppIntents.LiveActivityIntent", "com.apple.link.systemProtocol.SessionStarting"),
	("AppIntents.ForegroundContinuableIntent", "com.apple.link.systemProtocol.ForegroundContinuable"),
]

OUTPUT_FLAG_PROTOCOLS = {
	"AppIntents.OpensIntent": 1,
	"AppIntents.ShowsSnippetView": 2,
	"AppIntents.ProvidesDialog": 4,
	"AppIntents.ShowsSnippetIntent": 32,
	"AppIntents.IntentResult": 0,
	"AppIntents.ReturnsValue": 0,
}

PRIMITIVE_TYPE_IDS = {
	"Swift.String": 0,
	"Swift.Bool": 1,
	"Swift.Int": 2,
	"Swift.Int8": 2,
	"Swift.Int16": 2,
	"Swift.Int32": 2,
	"Swift.Int64": 2,
	"Swift.UInt": 2,
	"Swift.UInt8": 2,
	"Swift.UInt16": 2,
	"Swift.UInt32": 2,
	"Swift.UInt64": 2,
	"Swift.Double": 7,
	"Swift.Float": 7,
	"Foundation.Date": 8,
	"FoundationEssentials.Date": 8,
	"Foundation.DateComponents": 9,
	"FoundationEssentials.DateComponents": 9,
	"CoreLocation.CLPlacemark": 10,
	"Foundation.URL": 11,
	"FoundationEssentials.URL": 11,
	"Foundation.AttributedString": 12,
	"FoundationEssentials.AttributedString": 12,
}


def shutil_which(cmd: str) -> str | None:
	for directory in os.environ.get("PATH", "").split(os.pathsep):
		candidate = Path(directory) / cmd
		if candidate.is_file() and os.access(candidate, os.X_OK):
			return str(candidate)
	return None


def resolve_build_config(repo_root: Path, config: str | None) -> str:
	products = repo_root / ".build/out/Products"
	configs = [config] if config else ["Debug", "Release"]
	candidates: list[tuple[float, str]] = []
	for cfg in configs:
		widget_bin = products / f"{cfg}-iphoneos/Recon_Bolt_Widgets-Extension"
		app_bin = products / f"{cfg}-iphoneos/Recon_Bolt-App"
		for binary in (widget_bin, app_bin):
			if binary.is_file():
				candidates.append((binary.stat().st_mtime, cfg))
	if not candidates:
		raise FileNotFoundError(
			"Could not find compiled binaries under .build/out/Products/. Run `xtool dev build` first."
		)
	candidates.sort(key=lambda item: item[0], reverse=True)
	return candidates[0][1]


def constvalues_files_for_target(repo_root: Path, config: str, target_name: str) -> list[Path]:
	obj_dir = (
		repo_root
		/ f".build/out/Intermediates.noindex/ReconBolt.build/{config}-iphoneos/{target_name}-t.build/Objects-normal/arm64"
	)
	if not obj_dir.is_dir():
		raise FileNotFoundError(f"Missing objects directory for target {target_name}: {obj_dir}")

	output_maps = sorted(obj_dir.glob("*-OutputFileMap.json"))
	paths: list[Path] = []
	seen: set[Path] = set()
	if output_maps:
		for map_path in output_maps:
			try:
				mapping = json.loads(map_path.read_text(encoding="utf-8"))
			except Exception:
				continue
			if not isinstance(mapping, dict):
				continue
			for entry in mapping.values():
				if not isinstance(entry, dict):
					continue
				cv = entry.get("const-values")
				if not cv:
					continue
				p = Path(cv)
				if p.is_file() and p not in seen:
					seen.add(p)
					paths.append(p)
	if not paths:
		for cv in sorted(glob.glob(str(obj_dir / "*.swiftconstvalues"))):
			p = Path(cv)
			if p not in seen:
				seen.add(p)
				paths.append(p)
	return paths


def load_constvalues_for_targets(repo_root: Path, config: str, target_names: list[str]) -> list[dict[str, Any]]:
	records: list[dict[str, Any]] = []
	seen_types: set[str] = set()
	for target_name in target_names:
		for path in constvalues_files_for_target(repo_root, config, target_name):
			content = json.loads(path.read_text(encoding="utf-8"))
			if not isinstance(content, list):
				continue
			for rec in content:
				if not isinstance(rec, dict):
					continue
				tname = rec.get("typeName")
				if not tname or tname == "Swift.Never" or tname in seen_types:
					continue
				seen_types.add(tname)
				records.append(rec)
	return records


def load_binary_symbols(binary_path: Path) -> str:
	if not binary_path.is_file():
		raise FileNotFoundError(f"Missing compiled binary: {binary_path}")
	nm_bin = "llvm-nm" if shutil_which("llvm-nm") else "nm"
	return subprocess.check_output([nm_bin, str(binary_path)], text=True)


def short_identifier(full_type_name: str) -> str:
	return full_type_name.split(".", 1)[1] if "." in full_type_name else full_type_name


def localized(key: str) -> dict[str, Any]:
	return {"alternatives": [], "key": key}


def visibility(is_discoverable: bool = True) -> dict[str, Any]:
	return {"assistantOnly": False, "isDiscoverable": is_discoverable}


def declared_availability(record: dict[str, Any]) -> dict[str, Any]:
	annotations: dict[str, Any] = {
		"LNPlatformNameWildcard": {"introducedVersion": "*"},
	}
	for attr in record.get("availabilityAttributes", []):
		platform = PLATFORM_MAP.get(attr.get("platform", ""))
		if not platform:
			continue
		entry: dict[str, Any] = {}
		for key in ("introducedVersion", "deprecatedVersion", "obsoletedVersion"):
			val = attr.get(key)
			if isinstance(val, str) and val:
				entry[key] = val
		if attr.get("isDeprecated") is True:
			entry["deprecatedVersion"] = "*"
		if attr.get("isUnavailable") is True:
			entry["obsoletedVersion"] = "*"
		if entry:
			annotations[platform] = entry
	return annotations


def extract_arg(args: list[dict[str, Any]], label: str) -> dict[str, Any] | None:
	for arg in args:
		if arg.get("label") == label:
			return arg
	return None


def extract_literal(val: dict[str, Any] | None) -> str | None:
	if not val or not isinstance(val, dict):
		return None
	kind = val.get("valueKind")
	if kind == "RawLiteral":
		raw = val.get("value")
		return None if raw is None else str(raw)
	if kind == "InitCall":
		args = val.get("value", {}).get("arguments", [])
		for candidate_label in ("title", "name", "key", "stringLiteral", "description"):
			arg = extract_arg(args, candidate_label)
			if arg is not None:
				res = extract_literal(arg)
				if res is not None:
					return res
		if args:
			return extract_literal(args[0])
	return None


def associated_type(record: dict[str, Any], alias_name: str) -> str | None:
	for alias in record.get("associatedTypeAliases", []):
		if alias.get("typeAliasName") == alias_name:
			return alias.get("substitutedTypeName")
	return None


def static_props_map(record: dict[str, Any]) -> dict[str, dict[str, Any]]:
	return {
		p["label"]: p
		for p in record.get("properties", [])
		if "label" in p and p.get("isStatic") == "true"
	}


def all_props_map(record: dict[str, Any]) -> dict[str, dict[str, Any]]:
	result: dict[str, dict[str, Any]] = {}
	for p in record.get("properties", []):
		label = p.get("label")
		if label and (label not in result or p.get("isStatic") == "true"):
			result[label] = p
	return result


def prim(type_id: int) -> dict[str, Any]:
	return {"primitive": {"wrapper": {"typeIdentifier": type_id}}}


def array_vt(member_vt: dict[str, Any], capabilities: int) -> dict[str, Any]:
	return {
		"array": {
			"wrapper": {
				"capabilities": capabilities,
				"memberValueType": member_vt,
			}
		}
	}


def resolve_value_type(swift_type: str, type_index: dict[str, dict[str, Any]]) -> tuple[dict[str, Any], bool]:
	"""Map a Swift property type string into an Xcode 27.2 AppIntents valueType descriptor."""
	is_optional = False
	inner = swift_type.strip()
	if inner.startswith("Swift.Optional<") and inner.endswith(">"):
		is_optional = True
		inner = inner[len("Swift.Optional<"):-1]

	for prefix, cap in (("Swift.Array<", 3), ("Swift.Set<", 0)):
		if inner.startswith(prefix) and inner.endswith(">"):
			member_type = inner[len(prefix):-1]
			member_vt, _ = resolve_value_type(member_type, type_index)
			return array_vt(member_vt, cap), is_optional

	if inner in PRIMITIVE_TYPE_IDS:
		return prim(PRIMITIVE_TYPE_IDS[inner]), is_optional

	rec = type_index.get(inner)
	if rec is not None:
		conformances = set(rec.get("conformances", []))
		short_id = short_identifier(inner)
		if "AppIntents.AppEnum" in conformances:
			return {"linkEnumeration": {"wrapper": {"identifier": short_id}}}, is_optional
		if "AppIntents.AppEntity" in conformances:
			return {"entity": {"wrapper": {"typeName": short_id}}}, is_optional

	raise ValueError(f"Unsupported AppIntents value type: {swift_type}")


def resolvable_inputs(value_type: dict[str, Any]) -> list[dict[str, Any]]:
	if "primitive" not in value_type:
		return []
	type_id = value_type["primitive"]["wrapper"]["typeIdentifier"]
	if type_id == 0:
		candidates: list[dict[str, Any]] = [prim(2), prim(0), array_vt(prim(2), 3)]
	elif type_id == 1:
		candidates = [prim(1)]
	elif type_id in (2, 7):
		candidates = [prim(2), prim(7), prim(0)]
	elif type_id in (8, 9, 10):
		candidates = [prim(type_id)]
	elif type_id == 11:
		candidates = [prim(0), prim(11)]
	elif type_id == 12:
		candidates = [prim(0), prim(12)]
	else:
		candidates = []
	return [{"kindValue": 0, "valueType": vt} for vt in candidates]


def lookup_enum_case_raw_value(
	enum_identifier: str,
	case_name: str,
	type_index: dict[str, dict[str, Any]],
) -> str:
	for tname, rec in type_index.items():
		if "AppIntents.AppEnum" not in rec.get("conformances", []):
			continue
		if short_identifier(tname) != enum_identifier:
			continue
		for case in rec.get("cases", []):
			if case.get("name") == case_name:
				raw = case.get("rawValue")
				if isinstance(raw, str):
					return raw
	raise ValueError(f"Could not find rawValue for {enum_identifier}.{case_name}")


def encode_default_metadata(
	default_arg: dict[str, Any],
	value_type: dict[str, Any],
	type_index: dict[str, dict[str, Any]],
) -> tuple[int, list[Any]]:
	key = "LNValueTypeSpecificMetadataKeyDefaultValue"
	if "linkEnumeration" in value_type:
		if default_arg.get("valueKind") != "Enum":
			raise ValueError(f"Unsupported enum default valueKind: {default_arg}")
		enum_id = value_type["linkEnumeration"]["wrapper"]["identifier"]
		case_name = default_arg["value"]["name"]
		raw_val = lookup_enum_case_raw_value(enum_id, case_name, type_index)
		return 1, [key, {"string": {"wrapper": raw_val}}]

	if "primitive" in value_type:
		type_id = value_type["primitive"]["wrapper"]["typeIdentifier"]
		lit = extract_literal(default_arg)
		if lit is None:
			raise ValueError(f"Unsupported non-literal primitive default: {default_arg}")
		if type_id == 0:
			encoded: dict[str, Any] = {"string": {"wrapper": lit}}
		elif type_id == 1:
			encoded = {"int": {"wrapper": 1 if lit in ("true", "1") else 0}}
		elif type_id == 2:
			encoded = {"int": {"wrapper": int(lit)}}
		elif type_id == 7:
			encoded = {"double": {"wrapper": float(lit)}}
		else:
			raise ValueError(f"Unsupported primitive default typeIdentifier={type_id}")
		return 1, [key, encoded]

	raise ValueError(f"Unsupported default value for valueType={value_type}")


def compute_dynamic_options_support(
	value_type: dict[str, Any],
	type_index: dict[str, dict[str, Any]],
) -> int:
	elem = value_type.get("array", {}).get("wrapper", {}).get("memberValueType", value_type)
	if "entity" not in elem:
		return 0
	entity_short = elem["entity"]["wrapper"]["typeName"]
	for tname, rec in type_index.items():
		if "AppIntents.AppEntity" not in rec.get("conformances", []):
			continue
		if short_identifier(tname) != entity_short:
			continue
		if "AppIntents.TransientAppEntity" in rec.get("conformances", []):
			return 0
		default_query_name = associated_type(rec, "DefaultQuery")
		if default_query_name and default_query_name in type_index:
			q_confs = set(type_index[default_query_name].get("conformances", []))
			if "AppIntents.EntityStringQuery" in q_confs:
				return 2
		return 1
	return 1


def build_parameters(record: dict[str, Any], type_index: dict[str, dict[str, Any]]) -> list[dict[str, Any]]:
	parameters: list[dict[str, Any]] = []
	for prop in record.get("properties", []):
		wrappers = prop.get("propertyWrappers") or []
		intent_wrapper = next(
			(w for w in wrappers if isinstance(w, dict) and str(w.get("type", "")).endswith(".IntentParameter")),
			None,
		)
		if intent_wrapper is None:
			continue

		param_name = prop["label"]
		value_type, is_optional = resolve_value_type(prop["type"], type_index)

		wrapper_args = intent_wrapper.get("arguments", [])
		init_args = prop.get("value", {}).get("arguments", []) if prop.get("valueKind") == "InitCall" else []

		title_arg = extract_arg(wrapper_args, "title")
		if not title_arg or title_arg.get("valueKind") == "NilLiteral":
			title_arg = extract_arg(init_args, "title")
		param_title = extract_literal(title_arg)
		if not param_title:
			raise ValueError(f"Parameter {record['typeName']}.{param_name} has no literal title")

		desc_arg = extract_arg(wrapper_args, "description")
		if not desc_arg or desc_arg.get("valueKind") == "NilLiteral":
			desc_arg = extract_arg(init_args, "description")
		param_desc = (
			extract_literal(desc_arg)
			if desc_arg and desc_arg.get("valueKind") != "NilLiteral"
			else None
		)

		default_arg = extract_arg(wrapper_args, "default")
		if not default_arg or default_arg.get("valueKind") == "NilLiteral":
			default_arg = extract_arg(init_args, "default")

		if default_arg and default_arg.get("valueKind") != "NilLiteral":
			capabilities, type_specific = encode_default_metadata(default_arg, value_type, type_index)
		else:
			capabilities, type_specific = 0, []

		param_obj: dict[str, Any] = {
			"capabilities": capabilities,
			"dynamicOptionsSupport": compute_dynamic_options_support(value_type, type_index),
			"inputConnectionBehavior": 0,
			"isInput": False,
			"isOptional": is_optional,
			"name": param_name,
			"resolvableInputTypes": resolvable_inputs(value_type),
			"title": localized(param_title),
			"typeSpecificMetadata": type_specific,
			"valueType": value_type,
		}
		if param_desc:
			param_obj["parameterDescription"] = localized(param_desc)
		parameters.append(param_obj)

	return parameters


def action_result_flags_and_output(
	record: dict[str, Any],
	type_index: dict[str, dict[str, Any]],
) -> tuple[int, dict[str, Any] | None, bool]:
	flags = 0
	output_type: dict[str, Any] | None = None
	perform_is_never = False
	for alias in record.get("associatedTypeAliases", []):
		if alias.get("typeAliasName") != "PerformResult":
			continue
		if alias.get("substitutedTypeName") == "Swift.Never":
			perform_is_never = True
			flags |= 8
		for req in alias.get("opaqueTypeProtocolRequirements", []):
			if req not in OUTPUT_FLAG_PROTOCOLS:
				if str(req).startswith("AppIntents."):
					raise ValueError(f"Unsupported result protocol {req} on {record['typeName']}")
				continue
			flags |= OUTPUT_FLAG_PROTOCOLS[req]
		for req in alias.get("opaqueTypeSameTypeRequirements", []):
			if req.get("typeAliasName") == "AppIntents.IntentResult.Value":
				output_type, _ = resolve_value_type(req["substitutedTypeName"], type_index)
	return flags, output_type, perform_is_never


def build_action_entry(
	record: dict[str, Any],
	type_index: dict[str, dict[str, Any]],
) -> tuple[str, dict[str, Any]]:
	full_name = record["typeName"]
	identifier = short_identifier(full_name)
	mangled = record["mangledTypeName"]
	props = static_props_map(record)
	conformances = set(record.get("conformances", []))

	title_str = extract_literal(props.get("title"))
	if not title_str:
		raise ValueError(f"Intent {full_name} has no literal title")
	desc_str = extract_literal(props.get("description"))
	open_app = extract_literal(props.get("openAppWhenRun")) in ("true", "1")
	discoverable = extract_literal(props.get("isDiscoverable")) not in ("false", "0")

	output_flags, output_type, perform_is_never = action_result_flags_and_output(record, type_index)
	is_config = (
		("AppIntents.ControlConfigurationIntent" in conformances or "AppIntents.WidgetConfigurationIntent" in conformances)
		and (perform_is_never or associated_type(record, "PerformResult") is None)
	)
	if is_config and output_flags == 0:
		output_flags |= 8

	protocols: list[str] = []
	for swift_proto, link_proto in EMPTY_SYSTEM_PROTOCOLS:
		if swift_proto in conformances and link_proto not in protocols:
			protocols.append(link_proto)
	protocol_metadata: list[Any] = [item for proto in protocols for item in (proto, {"empty": {}})]

	action_obj: dict[str, Any] = {
		"assistantDefinedSchemaTraits": [],
		"assistantDefinedSchemas": [],
		"authenticationPolicy": 0,
		"availabilityAnnotations": declared_availability(record),
		"effectiveBundleIdentifiers": [],
		"fullyQualifiedTypeName": full_name,
		"identifier": identifier,
		"isAuthPolExplicit": False,
		"isDiscoverable": discoverable and (not is_config),
		"mangledTypeName": mangled,
		"mangledTypeNameByBundleIdentifier": {},
		"mangledTypeNameByBundleIdentifierV2": {},
		"mangledTypeNameV2": mangled,
		"openAppWhenRun": open_app,
		"outputFlags": output_flags,
		"parameters": build_parameters(record, type_index),
		"presentationStyle": 0,
		"requiredCapabilities": [],
		"supportedModes": 2 if open_app else 1,
		"systemProtocolMetadata": protocol_metadata,
		"systemProtocolMetadataV2": protocol_metadata,
		"systemProtocols": protocols,
		"title": localized(title_str),
		"typeSpecificMetadata": [],
		"visibilityMetadata": visibility(discoverable),
	}
	if desc_str:
		action_obj["descriptionMetadata"] = {
			"descriptionText": localized(desc_str),
			"searchKeywords": [],
		}
	if output_type is not None:
		action_obj["outputType"] = output_type
	return identifier, action_obj


def parse_display_representation(rep_val: dict[str, Any], fallback_title: str) -> dict[str, Any]:
	kind = rep_val.get("valueKind")
	if kind == "RawLiteral":
		return {"title": localized(str(rep_val.get("value", fallback_title)))}

	title = fallback_title
	subtitle: str | None = None
	system_image: str | None = None
	if kind == "InitCall":
		args = rep_val.get("value", {}).get("arguments", [])
		title_arg = extract_arg(args, "title")
		if title_arg is not None:
			lit = extract_literal(title_arg)
			if lit:
				title = lit
		sub_arg = extract_arg(args, "subtitle")
		if sub_arg is not None and sub_arg.get("valueKind") != "NilLiteral":
			subtitle = extract_literal(sub_arg)
		img_arg = extract_arg(args, "image")
		if img_arg and img_arg.get("valueKind") == "InitCall":
			img_args = img_arg.get("value", {}).get("arguments", [])
			sys_arg = extract_arg(img_args, "systemName")
			if sys_arg is not None:
				system_image = extract_literal(sys_arg)

	obj: dict[str, Any] = {"title": localized(title)}
	if subtitle:
		obj["subtitle"] = localized(subtitle)
	if system_image:
		image_payload = {"systemImageName": {"_0": system_image}}
		obj["image"] = image_payload
		obj["imageV2"] = image_payload
	return obj


def build_enum_entry(record: dict[str, Any]) -> dict[str, Any]:
	full_name = record["typeName"]
	identifier = short_identifier(full_name)
	mangled = record["mangledTypeName"]
	props = all_props_map(record)

	display_name = extract_literal(props.get("typeDisplayRepresentation")) or identifier
	declared_cases = record.get("cases", [])
	case_position = {c["name"]: idx for idx, c in enumerate(declared_cases) if "name" in c}
	case_raw = {c["name"]: c.get("rawValue", c["name"]) for c in declared_cases if "name" in c}

	ordered_cases: list[tuple[int, dict[str, Any]]] = []
	case_rep_prop = props.get("caseDisplayRepresentations")
	if case_rep_prop and case_rep_prop.get("valueKind") == "Dictionary":
		for pair in case_rep_prop.get("value", []):
			case_name = pair.get("key", {}).get("value", {}).get("name")
			if not case_name:
				continue
			pos = case_position.get(case_name, len(ordered_cases))
			raw_id = case_raw.get(case_name, case_name)
			rep_obj = parse_display_representation(pair.get("value", {}), case_name)
			ordered_cases.append((pos, {"identifier": raw_id, "displayRepresentation": rep_obj}))

	ordered_cases.sort(key=lambda item: item[0])

	return {
		"assistantDefinedSchemas": [],
		"availabilityAnnotations": declared_availability(record),
		"cases": [item[1] for item in ordered_cases],
		"displayTypeName": localized(display_name),
		"effectiveBundleIdentifiers": [],
		"fullyQualifiedTypeName": full_name,
		"identifier": identifier,
		"isSystem": False,
		"mangledTypeName": mangled,
		"mangledTypeNameByBundleIdentifier": {},
		"systemProtocolMetadata": [],
		"visibilityMetadata": visibility(True),
	}


def build_entity_entry(record: dict[str, Any], type_index: dict[str, dict[str, Any]]) -> tuple[str, dict[str, Any]]:
	full_name = record["typeName"]
	identifier = short_identifier(full_name)
	mangled = record["mangledTypeName"]
	props = all_props_map(record)
	conformances = set(record.get("conformances", []))

	display_name = extract_literal(props.get("typeDisplayRepresentation")) or identifier
	default_query_id = associated_type(record, "DefaultQuery")
	if not default_query_id:
		dq_type = props.get("defaultQuery", {}).get("type", "")
		default_query_id = dq_type or None

	entity_properties: list[dict[str, Any]] = []
	for prop in record.get("properties", []):
		label = prop.get("label", "")
		ptype = prop.get("type", "")
		if label.startswith("_") and ptype.startswith("AppIntents.EntityProperty<"):
			wrapped = ptype[len("AppIntents.EntityProperty<"):-1]
			vt, is_opt = resolve_value_type(wrapped, type_index)
			args = prop.get("value", {}).get("arguments", []) if prop.get("valueKind") == "InitCall" else []
			prop_title = extract_literal(extract_arg(args, "title")) or label[1:]
			prop_id = extract_literal(extract_arg(args, "identifier")) or label[1:]
			entity_properties.append({
				"capabilities": 0,
				"identifier": prop_id,
				"isOptional": is_opt,
				"title": localized(prop_title),
				"valueType": vt,
			})

	entity_obj: dict[str, Any] = {
		"assistantDefinedSchemas": [],
		"availabilityAnnotations": declared_availability(record),
		"displayTypeName": localized(display_name),
		"effectiveBundleIdentifiers": [],
		"entitySyncMetadata": {"entitySyncType": 0},
		"fullyQualifiedTypeName": full_name,
		"mangledTypeName": mangled,
		"mangledTypeNameByBundleIdentifier": {},
		"properties": entity_properties,
		"requiredCapabilities": [],
		"systemProtocolMetadata": [],
		"systemProtocolMetadataV2": [],
		"transient": "AppIntents.TransientAppEntity" in conformances,
		"typeName": identifier,
		"typeSpecificMetadata": [],
		"visibilityMetadata": visibility(True),
	}
	if default_query_id and not entity_obj["transient"]:
		entity_obj["defaultQueryIdentifier"] = default_query_id
	return identifier, entity_obj


def build_query_entry(record: dict[str, Any], all_records: list[dict[str, Any]]) -> tuple[str, dict[str, Any]]:
	full_name = record["typeName"]
	identifier = short_identifier(full_name)
	mangled = record["mangledTypeName"]
	conformances = set(record.get("conformances", []))

	capabilities = 0x42
	for proto, bit in (
		("AppIntents.EnumerableEntityQuery", 0x1),
		("AppIntents.EntityStringQuery", 0x4),
		("AppIntents.EntityPropertyQuery", 0x8),
		("AppIntents.IndexedEntityQuery", 0x100),
	):
		if proto in conformances:
			capabilities |= bit

	entity_full = associated_type(record, "Entity")
	if not entity_full:
		raise ValueError(f"EntityQuery {full_name} has no Entity associated type")
	entity_short = short_identifier(entity_full)

	is_default = any(
		"AppIntents.AppEntity" in r.get("conformances", [])
		and associated_type(r, "DefaultQuery") == full_name
		for r in all_records
	)

	return identifier, {
		"availabilityAnnotations": declared_availability(record),
		"capabilities": capabilities,
		"defaultQueryForEntity": is_default,
		"effectiveBundleIdentifiers": [],
		"entityType": entity_short,
		"fullyQualifiedIdentifier": full_name,
		"identifier": identifier,
		"mangledTypeName": mangled,
		"mangledTypeNameByBundleIdentifier": {},
		"parameters": [],
		"queryType": identifier,
		"resultValueType": {"entity": {"wrapper": {"typeName": entity_short}}},
		"sortingOptions": [],
		"visibilityMetadata": visibility(True),
	}


def generate_bundle(
	repo_root: Path,
	config: str,
	target_names: list[str],
	binary_path: Path,
	output_dir: Path,
	min_counts: tuple[int, int, int, int],
) -> None:
	records = load_constvalues_for_targets(repo_root, config, target_names)
	if not records:
		raise RuntimeError(f"No .swiftconstvalues records found for targets {target_names}")

	binary_symbols = load_binary_symbols(binary_path)
	appintent_records = [
		r for r in records
		if any(str(c).startswith("AppIntents.") for c in r.get("conformances", []))
	]
	type_index = {rec["typeName"]: rec for rec in appintent_records if "typeName" in rec}

	# Verify every AppIntents mangledTypeName is non-empty and linked into the binary.
	missing_symbols: list[str] = []
	for rec in appintent_records:
		mangled = rec.get("mangledTypeName", "")
		tname = rec.get("typeName", "<unknown>")
		if not mangled or mangled not in binary_symbols:
			missing_symbols.append(f"{tname} ({mangled})")
	if missing_symbols:
		raise RuntimeError(
			f"Mangled symbol verification failed against {binary_path}:\n  "
			+ "\n  ".join(missing_symbols)
		)

	actions: dict[str, Any] = {}
	enums: list[dict[str, Any]] = []
	entities: dict[str, Any] = {}
	queries: dict[str, Any] = {}

	for rec in appintent_records:
		conformances = set(rec.get("conformances", []))
		if "AppIntents.AppEnum" in conformances:
			enums.append(build_enum_entry(rec))
		elif "AppIntents.AppEntity" in conformances:
			ent_id, ent_obj = build_entity_entry(rec, type_index)
			entities[ent_id] = ent_obj
		elif "AppIntents.EntityQuery" in conformances:
			q_id, q_obj = build_query_entry(rec, appintent_records)
			queries[q_id] = q_obj
		elif "AppIntents.AppIntent" in conformances or "AppIntents.WidgetConfigurationIntent" in conformances:
			act_id, act_obj = build_action_entry(rec, type_index)
			actions[act_id] = act_obj

	enums.sort(key=lambda item: item["identifier"])

	min_act, min_enum, min_ent, min_q = min_counts
	if len(actions) < min_act or len(enums) < min_enum or len(entities) < min_ent or len(queries) < min_q:
		raise RuntimeError(
			f"Unexpected metadata counts for {output_dir}: "
			f"actions={len(actions)} (min {min_act}), "
			f"enums={len(enums)} (min {min_enum}), "
			f"entities={len(entities)} (min {min_ent}), "
			f"queries={len(queries)} (min {min_q})"
		)

	version_payload = (
		'{\n'
		f'  "toolsVersion" : "{TOOLS_VERSION}",\n'
		f'  "version" : "{VERSION_JSON_SCHEMA}"\n'
		'}'
	)
	actionsdata_payload = {
		"actions": actions,
		"assistantEntities": [],
		"assistantIntentNegativePhrases": [],
		"assistantIntents": [],
		"autoShortcuts": [],
		"entities": entities,
		"enums": enums,
		"generator": {
			"name": "xcode-tools",
			"version": TOOLS_VERSION,
		},
		"negativePhrases": [],
		"queries": queries,
		"shortcutTileColor": SHORTCUT_TILE_COLOR,
		"version": ACTIONSDATA_VERSION,
	}

	output_dir.mkdir(parents=True, exist_ok=True)
	(output_dir / "version.json").write_text(version_payload, encoding="utf-8")
	(output_dir / "extract.actionsdata").write_text(
		json.dumps(actionsdata_payload, sort_keys=True, separators=(",", ":"), ensure_ascii=False),
		encoding="utf-8",
	)

	print(f"Verified {len(appintent_records)} AppIntents types against {binary_path}")
	print(
		f"Generated {output_dir}: "
		f"{len(actions)} actions, {len(enums)} enums, {len(entities)} entities, {len(queries)} queries"
	)


def main() -> int:
	parser = argparse.ArgumentParser(description="Generate Metadata.appintents for Recon Bolt.")
	parser.add_argument("--config", choices=["Debug", "Release"], default=None)
	parser.add_argument("--target", choices=["widgets"], default="widgets")
	args = parser.parse_args()

	repo_root = Path(__file__).resolve().parent.parent
	config = resolve_build_config(repo_root, config=args.config)
	products = repo_root / f".build/out/Products/{config}-iphoneos"

	if args.target == "widgets":
		generate_bundle(
			repo_root=repo_root,
			config=config,
			target_names=["ReconBoltWidgetCore", "Recon_Bolt_Widgets"],
			binary_path=products / "Recon_Bolt_Widgets-Extension",
			output_dir=repo_root / "Widgets/Metadata.appintents",
			min_counts=(4, 0, 0, 0),
		)

	return 0


if __name__ == "__main__":
	sys.exit(main())
