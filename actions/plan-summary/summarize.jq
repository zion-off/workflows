def kind:
  .change.actions as $a
  | if $a == ["create"] then {sign: "+", label: "create"}
    elif $a == ["update"] then {sign: "+", label: "update"}
    elif $a == ["delete"] then {sign: "-", label: "delete"}
    elif ($a | sort) == ["create", "delete"] then {sign: "-", label: "replace"}
    else {sign: "+", label: ($a | join("/"))}
    end;

def changed:
  (.change.before // {}) as $before
  | (.change.after // {}) as $after
  | (.change.after_unknown // {}) as $unknown
  | [($before + $after | keys[]) | select(($unknown[.] // false) != true and $before[.] != $after[.])]
  | unique;

(.resource_changes // []) as $all
| ($all | map(select(.change.actions != ["no-op"] and .change.actions != ["read"]))) as $changes
| ($all | map(select(.change.actions == ["no-op"])) | length) as $unchanged
| ($changes | map(select(.change.actions | index("create"))) | length) as $add
| ($changes | map(select(.change.actions | index("update"))) | length) as $update
| ($changes | map(select(.change.actions | index("delete"))) | length) as $destroy
| if ($changes | length) > 0 then
    "```diff",
    ($changes[]
      | kind as $k
      | "\($k.sign) \(($k.label + "        ")[0:8]) \(.address)"
        + (if .change.actions == ["update"] and (changed | length) > 0 then "   changes: " + (changed | join(", ")) else "" end)),
    "```"
  else empty end,
  "Plan: \($add) to add, \($update) to change, \($destroy) to destroy. \($unchanged) unchanged."
