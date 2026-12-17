# Load user environment from ~/.config/environment.d/*.conf for Nushell.
# Variables already set by systemd are preserved, except self-referencing
# assignments such as PATH="$PATH:..." which extend the current value.

def envd_env_string [name: string] {
    let value = ($env | get -o $name)
    if $value == null {
        ""
    } else if (($value | describe) =~ '^list') {
        $value | str join (char esep)
    } else if (($value | describe) == "string") {
        $value
    } else {
        $value | into string
    }
}

def envd_has_self_ref [raw: string, key: string] {
    let pattern = '\$\{' + $key + '\}|\$' + $key + '($|[^A-Za-z0-9_])'
    ($raw =~ $pattern)
}

def envd_expand [raw: string] {
    mut out = ""
    let chars = ($raw | split chars)
    let count = ($chars | length)
    mut i = 0
    mut quote = ""
    mut escaped = false

    while $i < $count {
        let c = ($chars | get $i)

        if $escaped {
            if $c == "n" {
                $out += (char newline)
            } else if $c == "t" {
                $out += (char tab)
            } else if $c == "r" {
                $out += (char cr)
            } else {
                $out += $c
            }
            $escaped = false
            $i += 1
            continue
        }

        if $c == "\\" and $quote != "'" {
            $escaped = true
            $i += 1
            continue
        }

        if $quote == "'" {
            if $c == "'" {
                $quote = ""
            } else {
                $out += $c
            }
            $i += 1
            continue
        }

        if $c == "'" and $quote == "" {
            $quote = "'"
            $i += 1
            continue
        }

        if $c == '"' {
            if $quote == '"' {
                $quote = ""
            } else if $quote == "" {
                $quote = '"'
            } else {
                $out += $c
            }
            $i += 1
            continue
        }

        if $c == "$" and ($quote == "" or $quote == '"') {
            mut j = $i + 1
            mut name = ""
            mut valid = false

            if $j < $count and (($chars | get $j) == "{") {
                $j += 1
                mut closed = false
                while $j < $count and not $closed {
                    let nc = ($chars | get $j)
                    if $nc == "}" {
                        $closed = true
                    } else {
                        $name += $nc
                    }
                    $j += 1
                }
                if $closed and ($name =~ '^[A-Za-z_][A-Za-z0-9_]*$') {
                    $valid = true
                } else {
                    $name = ""
                }
            } else if $j < $count and (($chars | get $j) =~ '^[A-Za-z_]$') {
                $name += ($chars | get $j)
                $j += 1
                while $j < $count and (($chars | get $j) =~ '^[A-Za-z0-9_]$') {
                    $name += ($chars | get $j)
                    $j += 1
                }
                $valid = true
            }

            if $valid {
                $out += (envd_env_string $name)
                $i = $j
            } else {
                $out += "$"
                $i += 1
            }
            continue
        }

        $out += $c
        $i += 1
    }

    $out
}

mut envd_assigned = []
let envd_dir = ($nu.home-dir | path join ".config" "environment.d")
let envd_files = (if ($envd_dir | path exists) {
    glob ($envd_dir | path join "*.conf") | sort
} else {
    []
})

for file in $envd_files {
    let lines = (open --raw $file | lines)
    for line in $lines {
        let trimmed = ($line | str trim)
        if ($trimmed == "") or ($trimmed | str starts-with "#") or ($trimmed | str starts-with ";") {
            continue
        }
        if not ($trimmed | str contains "=") {
            continue
        }

        let parts = ($trimmed | split row -n 2 "=")
        let key = ($parts.0 | str trim)
        let raw = ($parts.1 | str trim)
        if not ($key =~ '^[A-Za-z_][A-Za-z0-9_]*$') {
            continue
        }

        let preexisting = ($key in $env)
        let self_ref = (envd_has_self_ref $raw $key)
        let assigned = ($key in $envd_assigned)
        if (not $preexisting) or $assigned or $self_ref {
            let value = (envd_expand $raw)
            let final = if $key == "PATH" {
                $value | split row (char esep)
            } else {
                $value
            }
            load-env { ($key): $final }
            if not $assigned {
                $envd_assigned = ($envd_assigned | append $key)
            }
        }
    }
}
