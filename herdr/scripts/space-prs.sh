#!/bin/sh
# Publica las PRs de cada space como metadatos del workspace ($pr, $pr2, $pr3) para las filas
# de spaces del sidebar (ui.sidebar.spaces.rows). Una PR por rama distinta entre los panes del
# space (sin main/master). Ejemplo: "#1234 ✓ aprobada", "#1234 ◐ en cola 27", "#1234 ✗ draft".
# "en cola N" = en la merge queue en la posición N; "✗ cola" = la cola la va a echar (UNMERGEABLE).
# Guarda además la lista en ~/.cache/herdr-space-prs/<workspace>.tsv para open-pr.sh.
# Lo lanza herdr como entrada `command` de ui.tab_bar_right; no imprime nada, así la entrada
# no ocupa sitio en la barra.
bin=${HERDR_BIN_PATH:-herdr}
ttl=900000 # 15 min: si el script deja de correr, el dato caduca en vez de quedarse viejo
cache="$HOME/.cache/herdr-space-prs"
mkdir -p "$cache"
tab=$(printf '\t')

panes=$("$bin" pane list 2>/dev/null |
  jq -r '.result.panes[] | select((.foreground_cwd // .cwd) != null) | "\(.workspace_id)\t\(.foreground_cwd // .cwd)"')

for ws in $(printf '%s\n' "$panes" | cut -f1 | sort -u); do
  # rama <tab> cwd, una línea por rama distinta del space
  branches=$(printf '%s\n' "$panes" | awk -F"$tab" -v w="$ws" '$1 == w {print $2}' | while read -r cwd; do
    b=$(git -C "$cwd" branch --show-current 2>/dev/null)
    [ -n "$b" ] && [ "$b" != main ] && [ "$b" != master ] && printf '%s\t%s\n' "$b" "$cwd"
  done | sort -u -t "$tab" -k1,1)

  : > "$cache/$ws.tsv.tmp"
  printf '%s\n' "$branches" | while IFS="$tab" read -r branch cwd; do
    [ -n "$branch" ] || continue
    pr=$(cd "$cwd" && gh pr view "$branch" --json number,url,title,state,isDraft,reviewDecision,statusCheckRollup 2>/dev/null) || continue
    # gh pr view no da la cola de merge: GraphQL, solo para PRs abiertas. Vacío si no está en cola.
    queue=""
    if [ "$(printf '%s' "$pr" | jq -r .state)" = OPEN ]; then
      queue=$(cd "$cwd" && gh api graphql -F owner='{owner}' -F name='{repo}' -F n="$(printf '%s' "$pr" | jq -r .number)" \
        -f query='query($owner:String!,$name:String!,$n:Int!){repository(owner:$owner,name:$name){pullRequest(number:$n){mergeQueueEntry{state position}}}}' \
        --jq '.data.repository.pullRequest.mergeQueueEntry // empty | "\(.state) \(.position)"' 2>/dev/null)
    fi
    printf '%s' "$pr" |
      jq -r --arg b "$branch" --arg q "$queue" '
        ([.statusCheckRollup[]? | (.conclusion // .state // "") | ascii_upcase]) as $c
        | (if   any($c[]; . == "FAILURE" or . == "ERROR" or . == "TIMED_OUT" or . == "ACTION_REQUIRED") then "✗"
           elif any($c[]; . == "" or . == "PENDING" or . == "IN_PROGRESS" or . == "QUEUED" or . == "EXPECTED") then "◐"
           elif ($c | length) > 0 then "✓" else "" end) as $ci
        | (if .state == "MERGED" then "merged"
           elif .state == "CLOSED" then "cerrada"
           elif .isDraft then "draft"
           elif ($q | startswith("UNMERGEABLE")) then "✗ cola"
           elif $q != "" then "en cola \($q | split(" ")[1])"
           elif .reviewDecision == "APPROVED" then "aprobada"
           elif .reviewDecision == "CHANGES_REQUESTED" then "cambios"
           else "review" end) as $st
        | ([("#\(.number)"), (if .state == "OPEN" then $ci else "" end), $st] | map(select(. != "")) | join(" ")) as $label
        | "\($label)\t\(.url)\t\($b)\t\(.title)"' >> "$cache/$ws.tsv.tmp"
  done
  mv -f "$cache/$ws.tsv.tmp" "$cache/$ws.tsv"

  set --
  n=0
  for key in pr pr2 pr3; do
    n=$((n + 1))
    label=$(sed -n "${n}p" "$cache/$ws.tsv" | cut -f1)
    if [ -n "$label" ]; then set -- "$@" --token "$key=$label"; else set -- "$@" --clear-token "$key"; fi
  done
  "$bin" workspace report-metadata "$ws" --source space-prs "$@" --ttl-ms "$ttl" >/dev/null 2>&1
done

# Listas de spaces que ya no existen
for f in "$cache"/*.tsv; do
  [ -e "$f" ] || continue
  printf '%s\n' "$panes" | cut -f1 | grep -qx "$(basename "$f" .tsv)" || rm -f "$f"
done
