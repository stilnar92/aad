# Compact description -> Excalidraw file. Used by diagram.sh.
def wrap($n): split("\n") | map(reduce (split(" ")[] | select(. != "")) as $w ([];
    if length > 0 and ((.[-1] + " " + $w) | length) <= $n then .[-1] += " " + $w else . + [$w] end)) | add // [""];
def abs: if . < 0 then -. else . end;
def base($id; $type; $x; $y; $w; $h): {id: $id, type: $type, x: $x, y: $y, width: $w, height: $h, angle: 0,
  strokeColor: "#1e1e1e", backgroundColor: "transparent", fillStyle: "solid", strokeWidth: 2, strokeStyle: "solid",
  roughness: 1, opacity: 100, groupIds: [], frameId: null, roundness: null, seed: 1, version: 1, versionNonce: 1,
  isDeleted: false, boundElements: [], updated: 1, link: null, locked: false};
def caption($id; $lines; $cx; $cy; $size; $owner):
  (([$lines[] | length] | max) * $size * 0.56 + 4) as $w | ($lines | length * $size * 1.25) as $h
  | base($id; "text"; $cx - $w / 2; $cy - $h / 2; $w; $h) + {text: ($lines | join("\n")), originalText: ($lines | join("\n")),
    fontSize: $size, fontFamily: 2, textAlign: "center", verticalAlign: "middle", containerId: $owner, autoResize: true, lineHeight: 1.25};
def look: {external: {backgroundColor: "#e9ecef", strokeStyle: "dashed"}, store: {backgroundColor: "#d0ebff"}, new: {backgroundColor: "#b2f2bb"},
  changed: {backgroundColor: "#ffec99"}, error: {backgroundColor: "#ffc9c9"}, note: {backgroundColor: "#fff9db", strokeWidth: 1}, start: {backgroundColor: "#e9ecef"}}[.] // {};
def shape: {choice: "diamond", start: "ellipse"}[.] // "rectangle";
def arrow($id; $pts; $e; $from; $to): ($pts | map(.[0])) as $xs | ($pts | map(.[1])) as $ys
  | (($e.text // "") | if . == "" then [] else wrap(20) end) as $l
  | base($id; "arrow"; $pts[0][0]; $pts[0][1]; ($xs | max - min); ($ys | max - min))
    + {points: ($pts | map([.[0] - $pts[0][0], .[1] - $pts[0][1]])), lastCommittedPoint: null, startArrowhead: null, endArrowhead: "arrow", elbowed: false,
       startBinding: (if $from then {elementId: $from, focus: 0, gap: 4} else null end), endBinding: (if $to then {elementId: $to, focus: 0, gap: 4} else null end),
       strokeStyle: (if $e.dashed then "dashed" else "solid" end), boundElements: (if $l == [] then [] else [{type: "text", id: ($id + "-t")}] end)},
    (if $l == [] then empty else
      (if ($pts | length) == 2 then [($pts[0][0] + $pts[1][0]) / 2, ($pts[0][1] + $pts[1][1]) / 2] else $pts[1] | [.[0], .[1] + ($pts[2][1] - $pts[1][1]) / 2] end) as $m
      | caption($id + "-t"; $l; $m[0]; $m[1]; 14; $id) end);
def box($id; $kind; $text; $cx; $cy; $w; $h; $bound):
  base($id; ($kind | shape); $cx - $w / 2; $cy - $h / 2; $w; $h) + ($kind | look)
    + {roundness: (if ($kind | shape) == "rectangle" then {type: 3} else null end), boundElements: ([{type: "text", id: ($id + "-t")}] + $bound)},
  caption($id + "-t"; $text; $cx; $cy; 16; $id);
def ids($list; $what): ([$list[].id] | group_by(.) | map(select(length > 1) | .[0])) as $d | if $d != [] then error("duplicate \($what): \($d | join(", "))") else . end;
def known($all; $list): ([$list[] | .from, .to] - [$all[].id] | unique) as $u | if $u != [] then error("unknown id in an arrow: \($u | map(tostring) | join(", "))") else . end;

def graph: . as $d | ($d.edges // []) as $edges | ids($d.nodes; "node") | known($d.nodes; $edges)
  | ([$d.nodes[] | [.col, .row]] | group_by(.) | map(select(length > 1) | .[0] | tostring)) as $same
  | if $same != [] then error("two nodes in one cell (col, row): \($same | join(" "))") else . end
  | [$d.nodes[] | . + {kind: (.kind // "box")} | . + ((if (.kind | shape) == "rectangle" then 22 else 15 end) as $n | {lines: (.text | wrap($n))})] as $n
  | ([$n[] | (.lines | length * 20) * (if (.kind | shape) == "rectangle" then 1 else 2 end) + 30] + [70] | max) as $h
  | [$n[] | . + {cx: (.col * 420), cy: (.row * ($h + 100))}] as $n | ($n | INDEX(.id)) as $at
  | [range($edges | length) as $i | $edges[$i] + {i: $i, key: ([$edges[$i].from, $edges[$i].to] | sort)}] as $e
  | [$e[] | . as $x | [$e[] | select(.key == $x.key)] as $twins | ($twins | map(.i) | index($x.i)) as $k
      | $at[$x.from] as $a | $at[$x.to] as $b
      | if $x.from == $x.to then
          {e: $x, pts: [[$a.cx + 110, $a.cy - 15], [$a.cx + 175, $a.cy - 15], [$a.cx + 175, $a.cy + 15], [$a.cx + 110, $a.cy + 15]]}
        else ($at[$x.key[0]]) as $p | ($at[$x.key[1]]) as $q
          | (($q.cx - $p.cx) as $u | ($q.cy - $p.cy) as $v | (($u * $u + $v * $v) | sqrt) as $len
             | (($k - (($twins | length) - 1) / 2) * 44) as $s | [-$v / $len * $s, $u / $len * $s]) as $o
          | ($b.cx - $a.cx) as $dx | ($b.cy - $a.cy) as $dy
          | def leave($kind; $dx; $dy): (110 + 4) as $w | ($h / 2 + 4) as $hh | (if $dx < 0 or ($dx == 0 and $o[0] < 0) then -1 else 1 end) as $sx | (if $dy < 0 or ($dy == 0 and $o[1] < 0) then -1 else 1 end) as $sy
              | if ($kind | shape) == "rectangle" then [(if $dx != 0 then ($sx * $w - $o[0]) / $dx else empty end), (if $dy != 0 then ($sy * $hh - $o[1]) / $dy else empty end)] | min
                elif ($kind | shape) == "diamond" then (1 - $sx * $o[0] / $w - $sy * $o[1] / $hh) / (($dx | abs) / $w + ($dy | abs) / $hh)
                else (($dx * $dx) / ($w * $w) + ($dy * $dy) / ($hh * $hh)) as $qa | (2 * ($o[0] * $dx / ($w * $w) + $o[1] * $dy / ($hh * $hh))) as $qb
                  | (($o[0] * $o[0]) / ($w * $w) + ($o[1] * $o[1]) / ($hh * $hh) - 1) as $qc | (-$qb + (($qb * $qb - 4 * $qa * $qc) | sqrt)) / (2 * $qa) end;
            leave($a.kind; $dx; $dy) as $t1 | leave($b.kind; -$dx; -$dy) as $t2
          | {e: $x, pts: [[$a.cx + $o[0] + $dx * $t1, $a.cy + $o[1] + $dy * $t1], [$b.cx + $o[0] - $dx * $t2, $b.cy + $o[1] - $dy * $t2]]} end] as $lines
  | [$lines[] | select(.e.from != .e.to) | . as $l | $n[] | select(.id != $l.e.from and .id != $l.e.to) | . as $m
      | select(any(range(41) / 40; . as $t | ($l.pts[0][0] + ($l.pts[1][0] - $l.pts[0][0]) * $t - $m.cx | abs) < 112 and ($l.pts[0][1] + ($l.pts[1][1] - $l.pts[0][1]) * $t - $m.cy | abs) < $h / 2 + 2))
      | "\($l.e.from) -> \($l.e.to) runs through \($m.id)"] as $hits
  | if $hits != [] then error("move a node to another col or row: \($hits | join("; "))") else . end
  | [($n[] | . as $m | box($m.id; $m.kind; $m.lines; $m.cx; $m.cy; 220; $h; [$lines[] | select(.e.from == $m.id or .e.to == $m.id) | {type: "arrow", id: "edge-\(.e.i)"}])),
     ($lines[] | arrow("edge-\(.e.i)"; .pts; .e; .e.from; .e.to))];

def sequence: . as $d | ids($d.participants; "participant") | known($d.participants; $d.messages)
  | [range($d.participants | length) as $i | $d.participants[$i] + {cx: ($i * 320)}] as $p | ($p | INDEX(.id)) as $at | 80 as $step
  | (60 + ($d.messages | length + 1) * $step) as $bottom
  | [($p[] | box(.id; .kind // "box"; (.text | wrap(22)); .cx; 0; 220; 70; []),
      (base(.id + "-life"; "line"; .cx; 35; 0; $bottom - 35) + {strokeStyle: "dashed", strokeWidth: 1, points: [[0, 0], [0, $bottom - 35]], lastCommittedPoint: null,
        startBinding: null, endBinding: null, startArrowhead: null, endArrowhead: null, customData: {lifeline: .id}})),
     (range($d.messages | length) as $i | $d.messages[$i] as $m | (60 + ($i + 1) * $step - 20) as $y | $at[$m.from].cx as $a | $at[$m.to].cx as $b
      | (if $a == $b then [[$a, $y - 15], [$a + 90, $y - 15], [$a + 90, $y + 15], [$a, $y + 15]] else [[$a, $y], [$b, $y]] end) as $pts
      | arrow("msg-\($i)"; $pts; $m + {text: "\($i + 1). \($m.text)"}; null; null))];

(if .type == "sequence" then sequence else graph end) as $els
| (([$els[] | .x] | min) as $x | ([$els[] | .y] | min) as $y | (.title // "") as $t
   | if $t == "" then [] else [caption("title"; [$t]; 0; 0; 24; null) | .x = $x | .y = $y - 60 | .textAlign = "left"] end) as $title
| {type: "excalidraw", version: 2, source: "aad", elements: ($title + $els), appState: {viewBackgroundColor: "#ffffff", gridSize: null}, files: {}}
