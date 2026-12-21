function build(raw) {
    const entries = JSON.parse(raw.replace(/^\s*\/\/.*$/gm, "").replace(/,(\s*[}\]])/g, "$1"))
    const result = []
    for (const id of Object.keys(entries)) {
        if (!/^(setup|appearance|trigger\.(toggle|hardware))(\.|$)/.test(id)) continue
        const item = entries[id]
        const parts = id.split(".")
        // Open the containing panel for actions so selection never changes a preference.
        const route = item.action ? (item.parent || parts.slice(0,-1).join(".")) : id
        if (!entries[route] || entries[route].action) continue
        const parents = parts.slice(0,-1).map((_,i) => entries[parts.slice(0,i+1).join(".")]?.label).filter(Boolean)
        result.push({name:item.label || id, genericName:["Settings", ...parents].join(" › "),
            icon:"preferences-system", route:route,
            keywords:[id.replace(/[.-]/g," "), item.description, item.aliases, item.searchTerms].join(" ")})
    }
    return result
}
