param([Parameter(Mandatory, Position=0)][string]$InputPath)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Get-Integer($value, [string]$field, [int]$minimum) {
    if (($value -isnot [long] -and $value -isnot [int]) -or $value -lt $minimum -or $value -gt 86400) {
        throw "$field must be a whole number from $minimum to 86400 seconds."
    }
    return [int]$value
}

function Get-Audit($data) {
    if ($data -isnot [System.Collections.IDictionary] -or $data.cues -isnot [array] -or $data.cues.Count -gt 500) {
        throw 'Use a cues array containing up to 500 entries.'
    }
    $groups = [System.Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    $ids = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $groupOrder = [System.Collections.Generic.List[string]]::new()
    foreach ($cue in $data.cues) {
        if ($cue -isnot [System.Collections.IDictionary] -or $cue.id -isnot [string] -or
            $cue.group -isnot [string] -or [string]::IsNullOrWhiteSpace($cue.id) -or
            [string]::IsNullOrWhiteSpace($cue.group) -or !$ids.Add($cue.id)) {
            throw 'Each cue needs a unique ID and a nonblank fixture group.'
        }
        $start = Get-Integer $cue.startSeconds 'startSeconds' 0
        $length = Get-Integer $cue.durationSeconds 'durationSeconds' 1
        if (!$groups.ContainsKey($cue.group)) {
            $groups[$cue.group] = [System.Collections.Generic.List[object]]::new()
            $groupOrder.Add($cue.group)
        }
        $groups[$cue.group].Add([pscustomobject]@{ id=$cue.id; start=$start; end=$start+$length })
    }
    $peak = 0
    $rows = [System.Collections.Generic.List[object]]::new()
    foreach ($group in $groupOrder) {
        $active = [System.Collections.Generic.List[object]]::new()
        $pairs = [System.Collections.Generic.List[object]]::new()
        $programmed = $union = $latest = 0
        foreach ($cue in ($groups[$group] | Sort-Object -Property start,end,id -CaseSensitive)) {
            for ($index = $active.Count - 1; $index -ge 0; $index--) {
                if ($active[$index].end -le $cue.start) { $active.RemoveAt($index) }
            }
            foreach ($prior in $active) {
                $pairs.Add([ordered]@{ first=$prior.id; second=$cue.id
                    overlapSeconds=[math]::Min($prior.end,$cue.end)-$cue.start })
            }
            $active.Add($cue)
            $peak = [Math]::Max($peak, $active.Count)
            $programmed += $cue.end - $cue.start
            $union += [math]::Max(0, $cue.end - [math]::Max($latest,$cue.start))
            $latest = [math]::Max($latest, $cue.end)
        }
        $rows.Add([ordered]@{ group=$group; programmedSeconds=$programmed; activeSeconds=$union
            overlapCount=$pairs.Count; overlaps=$pairs.ToArray() })
    }
    return [ordered]@{ peakConcurrentCues=$peak; cueCount=$data.cues.Count; groups=$rows.ToArray() }
}

try {
    $document = Get-Content -LiteralPath $InputPath -Raw | ConvertFrom-Json -AsHashtable -NoEnumerate
    Get-Audit $document | ConvertTo-Json -Depth 10 -Compress
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 2
}
