param(
    [string]$InputPath = "C:\Users\chipam\.gemini\antigravity\brain\25859687-f64f-48f7-9ec5-16d9580a674e\scratch\taco_raw.json",
    [string]$OutputPath = "C:\Users\chipam\.gemini\antigravity\scratch\terra-macros\data\foods-br.json"
)

$ErrorActionPreference = "Stop"

# Ensure UTF-8 handling in PowerShell 5.1
function Parse-Num($val) {
    if ($null -eq $val) { return 0.0 }
    if ($val -is [double] -or $val -is [float] -or $val -is [decimal] -or $val -is [int] -or $val -is [long]) {
        return [double]$val
    }
    $s = ([string]$val).Trim().Replace(',', '.')
    if ($s -eq "" -or $s -eq "NA" -or $s -eq "Tr" -or $s -eq "*" -or $s -eq "-") {
        return 0.0
    }
    $parsed = 0.0
    if ([double]::TryParse($s, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)) {
        return $parsed
    }
    return 0.0
}

function Round1([double]$v) { return [math]::Round($v, 1) }
function Round2([double]$v) { return [math]::Round($v, 2) }
function Round0([double]$v) { return [int][math]::Round($v, 0) }

function Remove-Accents([string]$s) {
    if ([string]::IsNullOrEmpty($s)) { return "" }
    $norm = $s.Normalize([System.Text.NormalizationForm]::FormD)
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $norm.ToCharArray()) {
        $cat = [System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch)
        if ($cat -ne [System.Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$sb.Append($ch)
        }
    }
    return $sb.ToString().ToLowerInvariant()
}

function Get-Category([string]$tacoCat, [string]$desc) {
    $d = Remove-Accents $desc
    # Separate roots/tubers cleanly into raizes
    if ($d -match '\b(mandioca|aipim|macaxeira|batata|inhame|cara|cará|mandioquinha|baroa|tapioca|polvilho|sagu|inhame)\b' -and $tacoCat -notmatch 'Produtos açucarados|Bebidas') {
        if ($d -notmatch 'batata\s*palha|salgadinho') {
            return "raizes"
        }
    }
    switch ($tacoCat) {
        "Frutas e derivados" { return "frutas" }
        "Verduras, hortaliças e derivados" { return "verduras" }
        "Cereais e derivados" {
            if ($d -match '\b(pao|paes|biscoito|bolacha|bolo|macarrao|massa|torrada|croissant|panetone|rosca|pizza)\b') {
                return "paes_pratos"
            }
            return "graos"
        }
        "Leguminosas e derivados" { return "leguminosas" }
        "Carnes e derivados" { return "carnes" }
        "Pescados e frutos do mar" { return "peixes" }
        "Ovos e derivados" { return "ovos_laticinios" }
        "Leite e derivados" { return "ovos_laticinios" }
        "Nozes e sementes" { return "oleaginosas" }
        "Gorduras e óleos" { return "gorduras" }
        "Alimentos preparados" { return "paes_pratos" }
        "Bebidas (alcoólicas e não alcoólicas)" { return "bebidas_extras" }
        "Produtos açucarados" { return "bebidas_extras" }
        "Miscelâneas" { return "bebidas_extras" }
        "Outros alimentos industrializados" { return "paes_pratos" }
        default { return "bebidas_extras" }
    }
}

function Get-Measures([string]$cat, [string]$desc) {
    $d = Remove-Accents $desc
    if ($d -match 'castanha-do-para|castanha-do-brasil') {
        return @(
            @{ l = "1 unidade"; g = 4 },
            @{ l = "2 unidades"; g = 8 },
            @{ l = "Punhado (5 un)"; g = 20 },
            @{ l = "100 g"; g = 100 }
        )
    }
    if ($d -match 'castanha-de-caju|amendoa|avela|macadamia|noz|nozes|pistache') {
        return @(
            @{ l = "1 punhado"; g = 20 },
            @{ l = "1 colher sopa"; g = 12 },
            @{ l = "30 g (porção)"; g = 30 },
            @{ l = "100 g"; g = 100 }
        )
    }
    if ($d -match 'amendoim|chia|linhaca|gergelim|semente') {
        return @(
            @{ l = "1 colher chá"; g = 5 },
            @{ l = "1 colher sopa"; g = 15 },
            @{ l = "2 colheres sopa"; g = 30 },
            @{ l = "100 g"; g = 100 }
        )
    }
    if ($d -match '\bovo\b') {
        return @(
            @{ l = "1 unidade"; g = 50 },
            @{ l = "2 unidades"; g = 100 },
            @{ l = "3 unidades"; g = 150 }
        )
    }
    if ($d -match '\bbanana\b') {
        return @(
            @{ l = "1 unidade pequena"; g = 65 },
            @{ l = "1 unidade média"; g = 90 },
            @{ l = "100 g"; g = 100 }
        )
    }
    if ($d -match '\bmaca\b|\bpera\b|\blaranja\b|\btangerina\b|\bmexerica\b|\bpessego\b|\bgoiaba\b|\bkiwi\b|\bameixa\b') {
        return @(
            @{ l = "1 unidade média"; g = 130 },
            @{ l = "1/2 unidade"; g = 65 },
            @{ l = "100 g"; g = 100 }
        )
    }
    if ($d -match 'melancia|melao|abacaxi|mamao|manga|jaca') {
        return @(
            @{ l = "1 fatia média"; g = 120 },
            @{ l = "1 xícara picada"; g = 160 },
            @{ l = "100 g"; g = 100 }
        )
    }
    if ($d -match 'abacate') {
        return @(
            @{ l = "2 colheres sopa"; g = 45 },
            @{ l = "1/2 unidade"; g = 100 },
            @{ l = "1 unidade peq."; g = 160 }
        )
    }
    if ($d -match '\b(azeite|oleo|manteiga|margarina|banha|mel|melado|pasta de amendoim)\b') {
        return @(
            @{ l = "1 colher chá"; g = 5 },
            @{ l = "1 colher sopa"; g = 13 },
            @{ l = "2 colheres sopa"; g = 26 },
            @{ l = "100 g"; g = 100 }
        )
    }
    if ($d -match '\b(feijao|lentilha|grao-de-bico|ervilha)\b' -and $d -match 'cozid') {
        return @(
            @{ l = "1 colher sopa"; g = 20 },
            @{ l = "1 concha média"; g = 86 },
            @{ l = "1 concha cheia"; g = 140 },
            @{ l = "100 g"; g = 100 }
        )
    }
    if ($d -match '\barroz\b') {
        return @(
            @{ l = "1 colher sopa"; g = 25 },
            @{ l = "1 escumadeira"; g = 80 },
            @{ l = "1 prato (porção)"; g = 150 },
            @{ l = "100 g"; g = 100 }
        )
    }
    if ($d -match '\b(pao|torrada)\b') {
        return @(
            @{ l = "1 fatia / un"; g = 35 },
            @{ l = "1 pão francês"; g = 50 },
            @{ l = "2 fatias"; g = 70 },
            @{ l = "100 g"; g = 100 }
        )
    }
    if ($d -match '\b(leite|suco|cafe|cha|refrigerante|agua de coco|vitamina|iogurte|kefir)\b' -and $d -notmatch 'em po|po,|condensado') {
        return @(
            @{ l = "1 xícara (200ml)"; g = 200 },
            @{ l = "1 copo (250ml)"; g = 250 },
            @{ l = "100 ml"; g = 100 }
        )
    }
    if ($d -match '\bqueijo\b|\bricota\b|\bmuçarela\b|\bmussarela\b|\bminas\b|\bprato\b|\bcoalho\b') {
        return @(
            @{ l = "1 fatia"; g = 30 },
            @{ l = "2 fatias"; g = 60 },
            @{ l = "100 g"; g = 100 }
        )
    }
    switch ($cat) {
        "frutas" {
            return @(@{ l = "1 porção peq."; g = 80 }, @{ l = "1 unidade/fatia"; g = 120 }, @{ l = "100 g"; g = 100 })
        }
        "verduras" {
            return @(@{ l = "1 pires"; g = 50 }, @{ l = "1 xícara"; g = 80 }, @{ l = "100 g"; g = 100 })
        }
        "raizes" {
            return @(@{ l = "1 pedaço peq."; g = 60 }, @{ l = "1 unidade/pedaço"; g = 120 }, @{ l = "100 g"; g = 100 })
        }
        "carnes" {
            return @(@{ l = "1 bife/filé peq."; g = 80 }, @{ l = "1 filé médio"; g = 120 }, @{ l = "1 bife grande"; g = 180 }, @{ l = "100 g"; g = 100 })
        }
        "peixes" {
            return @(@{ l = "1 posta/filé peq."; g = 90 }, @{ l = "1 filé médio"; g = 130 }, @{ l = "100 g"; g = 100 })
        }
        "graos" {
            return @(@{ l = "1 colher sopa"; g = 20 }, @{ l = "1/2 xícara"; g = 60 }, @{ l = "100 g"; g = 100 })
        }
        "leguminosas" {
            return @(@{ l = "1 colher sopa"; g = 20 }, @{ l = "1 concha"; g = 86 }, @{ l = "100 g"; g = 100 })
        }
        "oleaginosas" {
            return @(@{ l = "1 colher sopa"; g = 15 }, @{ l = "1 punhado"; g = 30 }, @{ l = "100 g"; g = 100 })
        }
        "gorduras" {
            return @(@{ l = "1 colher chá"; g = 5 }, @{ l = "1 colher sopa"; g = 13 }, @{ l = "100 g"; g = 100 })
        }
        "paes_pratos" {
            return @(@{ l = "1 porção peq."; g = 80 }, @{ l = "1 porção média"; g = 150 }, @{ l = "100 g"; g = 100 })
        }
        default {
            return @(@{ l = "1 colher sopa"; g = 15 }, @{ l = "1 porção"; g = 50 }, @{ l = "100 g"; g = 100 })
        }
    }
}

function Add-Rich([System.Collections.ArrayList]$list, [string]$name, [string]$lvl, [string]$info, [bool]$front = $false) {
    foreach ($existing in $list) {
        if ($existing.n -eq $name) { return }
    }
    $item = @{ n = $name; lvl = $lvl; info = $info }
    if ($front) {
        [void]$list.Insert(0, $item)
    } else {
        [void]$list.Add($item)
    }
}

function Get-CuratedRich([string]$nameNorm, [string]$cat) {
    $res = New-Object System.Collections.ArrayList

    # Brazil Nut — Selenium powerhouse!
    if ($nameNorm -match 'castanha-do-para|castanha-do-brasil') {
        [void]$res.Add(@{ n = "Selênio"; lvl = "altissimo"; info = "1 a 2 unidades já suprem 100% da meta diária de selênio — antioxidante essencial para a tireoide e imunidade."; front = $true })
        [void]$res.Add(@{ n = "Vitamina E"; lvl = "alto"; info = "Protege as células contra o envelhecimento precoce e estresse oxidativo." })
        [void]$res.Add(@{ n = "Gorduras Boas"; lvl = "alto"; info = "Rica em ácidos graxos insaturados que apoiam a saúde do coração e saciedade." })
        return $res
    }

    # Fish & seafood -> Selenium, Omega-3, B12, Vitamin D
    if ($cat -eq "peixes") {
        if ($nameNorm -match 'salmao|sardinha|atum|cavala|arenque|truta|anchova|manjuba') {
            [void]$res.Add(@{ n = "Ômega-3"; lvl = "altissimo"; info = "Gordura anti-inflamatória fundamental para cérebro, memória e coração."; front = $true })
            [void]$res.Add(@{ n = "Vitamina D"; lvl = "alto"; info = "Importante para ossos fortes, imunidade e equilíbrio hormonal." })
        }
        [void]$res.Add(@{ n = "Vitamina B12"; lvl = "alto"; info = "Essencial para energia, sistema nervoso e formação do sangue." })
        [void]$res.Add(@{ n = "Selênio"; lvl = "alto"; info = "Mineral antioxidante importante para a tireoide e defesas do corpo." })
    }

    # Eggs
    if ($nameNorm -match '\bovo\b|\bgema\b') {
        [void]$res.Add(@{ n = "Colina"; lvl = "alto"; info = "Nutriente-chave para memória, foco e saúde do fígado." })
        [void]$res.Add(@{ n = "Vitamina B12"; lvl = "alto"; info = "Sustenta a energia diária e o sistema nervoso." })
        [void]$res.Add(@{ n = "Selênio"; lvl = "fonte"; info = "Contribui para imunidade e saúde da tireoide." })
        if ($nameNorm -notmatch 'clara') {
            [void]$res.Add(@{ n = "Vitamina D"; lvl = "fonte"; info = "Apoia absorção de cálcio e sistema imune." })
        }
    }

    # Meats & liver
    if ($cat -eq "carnes") {
        if ($nameNorm -match 'figado') {
            [void]$res.Add(@{ n = "Vitamina B12"; lvl = "altissimo"; info = "Uma das fontes mais concentradas de B12 da natureza."; front = $true })
            [void]$res.Add(@{ n = "Vitamina A"; lvl = "altissimo"; info = "Essencial para visão, pele e imunidade." })
            [void]$res.Add(@{ n = "Ferro"; lvl = "altissimo"; info = "Ferro heme de altíssima absorção contra anemia." })
            [void]$res.Add(@{ n = "Folato (B9)"; lvl = "alto"; info = "Apoia renovação celular e energia." })
        } else {
            [void]$res.Add(@{ n = "Vitamina B12"; lvl = "alto"; info = "Fundamental para sistema nervoso, foco e disposição." })
            if ($nameNorm -match 'frango|peru|bovin|carne|patinho|acem|coxao|maminha|picanha|alcatra|file|lombo') {
                [void]$res.Add(@{ n = "Selênio"; lvl = "fonte"; info = "Apoia o metabolismo da tireoide e imunidade." })
            }
        }
    }

    # Dairy
    if ($cat -eq "ovos_laticinios" -and $nameNorm -match 'leite|queijo|iogurte|ricota|requeijao|kefir|coalhada') {
        [void]$res.Add(@{ n = "Vitamina B12"; lvl = "fonte"; info = "Importante para energia e saúde neurológica." })
        if ($nameNorm -match 'iogurte|kefir|coalhada') {
            [void]$res.Add(@{ n = "Probióticos"; lvl = "alto"; info = "Bactérias benéficas que ajudam o intestino e a imunidade." })
        }
    }

    # Nuts & seeds
    if ($cat -eq "oleaginosas") {
        [void]$res.Add(@{ n = "Gorduras Boas"; lvl = "alto"; info = "Gorduras mono e poli-insaturadas que favorecem o coração e a saciedade." })
        if ($nameNorm -match 'amendoa|avela|girassol|amendoim|castanha') {
            [void]$res.Add(@{ n = "Vitamina E"; lvl = "alto"; info = "Potente antioxidante natural que protege pele e células." })
        }
        if ($nameNorm -match 'chia|linhaca|noz|nozes') {
            [void]$res.Add(@{ n = "Ômega-3"; lvl = "altissimo"; info = "Rica fonte vegetal de ômega-3 (ALA) com ação anti-inflamatória."; front = $true })
        }
        if ($nameNorm -match 'abobora|girassol|gergelim') {
            [void]$res.Add(@{ n = "Vitamina E"; lvl = "fonte"; info = "Apoia proteção celular e saúde vascular." })
        }
    }

    # Olive oil & avocado
    if ($nameNorm -match 'azeite') {
        [void]$res.Add(@{ n = "Gorduras Boas"; lvl = "altissimo"; info = "Ácido oleico (ômega-9) amigo do coração e controle inflamatório."; front = $true })
        [void]$res.Add(@{ n = "Polifenóis"; lvl = "alto"; info = "Antioxidantes naturais do azeite extravirgem." })
        [void]$res.Add(@{ n = "Vitamina E"; lvl = "alto"; info = "Proteção antioxidante para células e vasos sanguíneos." })
    }
    if ($nameNorm -match 'abacate') {
        [void]$res.Add(@{ n = "Gorduras Boas"; lvl = "alto"; info = "Gordura monoinsaturada que traz saciedade e ajuda a absorver vitaminas."; front = $true })
        [void]$res.Add(@{ n = "Folato (B9)"; lvl = "fonte"; info = "Importante para renovação celular e energia." })
        [void]$res.Add(@{ n = "Vitamina E"; lvl = "fonte"; info = "Antioxidante natural para pele e imunidade." })
    }

    # Lycopene
    if ($nameNorm -match 'tomate|melancia|goiaba') {
        [void]$res.Add(@{ n = "Licopeno"; lvl = "alto"; info = "Antioxidante carotenoide associado à saúde cardiovascular e celular." })
    }

    # Anthocyanins
    if ($nameNorm -match 'acai|jabuticaba|mirtilo|amora|uva.*rox|uva.*preta|framboesa|cereja') {
        [void]$res.Add(@{ n = "Antocianinas"; lvl = "alto"; info = "Pigmentos roxos antioxidantes que protegem vasos e células."; front = $true })
    }

    # Beta-carotene
    if ($nameNorm -match 'cenoura|abobora|manga|mamao|batata-doce|damasco|caqui|acerola|pequi|dende') {
        [void]$res.Add(@{ n = "Betacaroteno"; lvl = "alto"; info = "Precursor da vitamina A que favorece visão, pele e imunidade." })
    }

    # Folate (B9)
    if ($nameNorm -match 'espinafre|couve|brocolis|rucula|agriao|feijao|lentilha|grao-de-bico|aspargo|beterraba') {
        [void]$res.Add(@{ n = "Folato (B9)"; lvl = "alto"; info = "Essencial para formação de células, sangue e bom humor." })
    }

    # Polyphenols
    if ($nameNorm -match 'cacau|chocolate.*amargo|chocolate.*70|cafe\b|cha\s*verde|canela|curcuma|gengibre') {
        [void]$res.Add(@{ n = "Polifenóis"; lvl = "alto"; info = "Compostos antioxidantes e anti-inflamatórios naturais." })
    }

    return $res
}

function Compute-AutoRich([double]$p, [double]$fib, [hashtable]$micros) {
    $auto = New-Object System.Collections.ArrayList

    # Daily Reference Values (ANVISA/adult average)
    $checks = @(
        @{ key = "vitc"; name = "Vitamina C"; dv = 100.0; info = "Fortalece a imunidade, produção de colágeno e absorção de ferro." },
        @{ key = "fe";   name = "Ferro";      dv = 14.0;  info = "Essencial para oxigenação do sangue, energia e prevenção da anemia." },
        @{ key = "ca";   name = "Cálcio";     dv = 1000.0; info = "Fundamental para ossos, dentes e contração muscular." },
        @{ key = "mg";   name = "Magnésio";   dv = 400.0; info = "Apoia relaxamento muscular, sono, energia e sistema nervoso." },
        @{ key = "k";    name = "Potássio";   dv = 3500.0; info = "Equilibra líquidos, pressão arterial e evita cãibras." },
        @{ key = "zn";   name = "Zinco";      dv = 11.0;  info = "Importante para imunidade, cicatrização e hormônios." },
        @{ key = "phos"; name = "Fósforo";    dv = 700.0; info = "Trabalha junto ao cálcio nos ossos e na geração de energia." },
        @{ key = "vita"; name = "Vitamina A"; dv = 800.0; info = "Essencial para visão, saúde da pele e defesas do organismo." },
        @{ key = "cu";   name = "Cobre";      dv = 0.9;   info = "Auxilia na formação de glóbulos vermelhos e imunidade." },
        @{ key = "mn";   name = "Manganês";   dv = 2.3;   info = "Participa do metabolismo energético e proteção antioxidante." },
        @{ key = "b1";   name = "Vitamina B1"; dv = 1.2;  info = "Ajuda a transformar carboidratos em energia para o cérebro." },
        @{ key = "b2";   name = "Vitamina B2"; dv = 1.3;  info = "Apoia produção de energia, pele e visão." },
        @{ key = "b3";   name = "Vitamina B3"; dv = 16.0; info = "Contribui para metabolismo energético e sistema nervoso." },
        @{ key = "b6";   name = "Vitamina B6"; dv = 1.3;  info = "Essencial para síntese de proteínas e neurotransmissores." }
    )

    if ($p -ge 20) {
        [void]$auto.Add(@{ score = ($p / 50.0) + 0.5; n = "Proteína"; lvl = "alto"; info = "Excelente aporte proteico para músculos, recuperação e saciedade." })
    } elseif ($p -ge 12) {
        [void]$auto.Add(@{ score = ($p / 50.0); n = "Proteína"; lvl = "fonte"; info = "Boa fonte de proteínas para o dia a dia." })
    }

    if ($fib -ge 6) {
        [void]$auto.Add(@{ score = ($fib / 25.0) + 0.3; n = "Fibras"; lvl = "alto"; info = "Promove saúde intestinal, saciedade e controle da glicemia." })
    } elseif ($fib -ge 3) {
        [void]$auto.Add(@{ score = ($fib / 25.0); n = "Fibras"; lvl = "fonte"; info = "Ajuda no funcionamento intestinal e na saciedade." })
    }

    foreach ($ck in $checks) {
        if ($micros.ContainsKey($ck.key)) {
            $val = [double]$micros[$ck.key]
            $pct = $val / $ck.dv
            if ($pct -ge 0.60) {
                [void]$auto.Add(@{ score = $pct; n = $ck.name; lvl = "altissimo"; info = $ck.info })
            } elseif ($pct -ge 0.30) {
                [void]$auto.Add(@{ score = $pct; n = $ck.name; lvl = "alto"; info = $ck.info })
            } elseif ($pct -ge 0.15) {
                [void]$auto.Add(@{ score = $pct; n = $ck.name; lvl = "fonte"; info = $ck.info })
            }
        }
    }

    return $auto | Sort-Object -Property score -Descending
}

$rawJson = [System.IO.File]::ReadAllText($InputPath, [System.Text.Encoding]::UTF8)
$tacoItems = $rawJson | ConvertFrom-Json

$catalog = New-Object System.Collections.ArrayList

foreach ($row in $tacoItems) {
    $idNum = $row.id
    $desc = ([string]$row.description).Trim()

    # Make Brazil nut immediately findable as Castanha-do-pará OR Castanha-do-Brasil
    if ($idNum -eq 589) {
        $desc = "Castanha-do-pará (Castanha-do-Brasil), crua"
    }

    $cat = Get-Category ([string]$row.category) $desc
    $kcal = Round0 (Parse-Num $row.energy_kcal)
    $p = Round1 (Parse-Num $row.protein_g)
    $f = Round1 (Parse-Num $row.lipid_g)
    $c = Round1 (Parse-Num $row.carbohydrate_g)
    $fib = Round1 (Parse-Num $row.fiber_g)

    $micros = @{}
    $mMap = @{
        ca   = Parse-Num $row.calcium_mg
        mg   = Parse-Num $row.magnesium_mg
        fe   = Parse-Num $row.iron_mg
        k    = Parse-Num $row.potassium_mg
        na   = Parse-Num $row.sodium_mg
        zn   = Parse-Num $row.zinc_mg
        phos = Parse-Num $row.phosphorus_mg
        mn   = Parse-Num $row.manganese_mg
        cu   = Parse-Num $row.copper_mg
        vitc = Parse-Num $row.vitaminC_mg
        vita = [math]::Max((Parse-Num $row.rae_mcg), [math]::Max((Parse-Num $row.re_mcg), (Parse-Num $row.retinol_mcg)))
        b1   = Parse-Num $row.thiamine_mg
        b2   = Parse-Num $row.riboflavin_mg
        b3   = Parse-Num $row.niacin_mg
        b6   = Parse-Num $row.pyridoxine_mg
    }
    foreach ($key in $mMap.Keys) {
        $v = [double]$mMap[$key]
        if ($v -gt 0.01) {
            if ($key -in @("b1","b2","b6","cu","mn")) {
                $micros[$key] = Round2 $v
            } else {
                $micros[$key] = Round1 $v
            }
        }
    }

    # Build rich list: prioritized curated items first, then top auto-detected nutrients (max 5 total)
    $richList = New-Object System.Collections.ArrayList
    $nameNorm = Remove-Accents $desc
    $curated = Get-CuratedRich $nameNorm $cat
    foreach ($cr in $curated) {
        Add-Rich $richList $cr.n $cr.lvl $cr.info ([bool]($cr.front))
    }
    $auto = Compute-AutoRich $p $fib $micros
    foreach ($au in $auto) {
        if ($richList.Count -ge 5) { break }
        Add-Rich $richList $au.n $au.lvl $au.info $false
    }

    $entry = [ordered]@{
        id       = "taco-$idNum"
        name     = $desc
        cat      = $cat
        kcal     = $kcal
        c        = $c
        p        = $p
        f        = $f
        fib      = $fib
        rich     = @($richList | Select-Object -First 5)
        micros   = $micros
        measures = Get-Measures $cat $desc
    }
    [void]$catalog.Add($entry)
}

# Curated popular/regional Brazilian foods complementing TACO (values per 100g)
function New-Extra($id, $name, $cat, $kcal, $c, $p, $f, $fib, $rich, $micros, $measures) {
    return [ordered]@{
        id       = $id
        name     = $name
        cat      = $cat
        kcal     = $kcal
        c        = $c
        p        = $p
        f        = $f
        fib      = $fib
        rich     = $rich
        micros   = $micros
        measures = $measures
    }
}

$mFruta = @(@{ l = "1 porção"; g = 100 }, @{ l = "1 xícara"; g = 140 }, @{ l = "100 g"; g = 100 })
$mCol   = @(@{ l = "1 colher chá"; g = 5 }, @{ l = "1 colher sopa"; g = 15 }, @{ l = "2 colheres sopa"; g = 30 }, @{ l = "100 g"; g = 100 })
$mCopo  = @(@{ l = "100 ml"; g = 100 }, @{ l = "1 copo (200ml)"; g = 200 }, @{ l = "1 copo grande"; g = 250 })

$extras = @(
    (New-Extra "br-acai-puro" "Açaí, polpa pura sem açúcar" "frutas" 58 6.2 0.8 3.9 2.6 @(
        @{ n = "Antocianinas"; lvl = "altissimo"; info = "Altíssimo poder antioxidante que protege células e circulação." },
        @{ n = "Gorduras Boas"; lvl = "fonte"; info = "Contém ácido oleico semelhante ao do azeite." },
        @{ n = "Fibras"; lvl = "fonte"; info = "Apoia saciedade e saúde intestinal." }
    ) @{ ca = 35; fe = 1.5; k = 124; mg = 17 } @(@{ l = "1 sachê (100g)"; g = 100 }, @{ l = "1 tigela (200g)"; g = 200 }, @{ l = "1 colher sopa"; g = 20 })),

    (New-Extra "br-acai-tigela" "Açaí na tigela (com xarope de guaraná)" "paes_pratos" 122 21.5 1.1 3.8 2.1 @(
        @{ n = "Antocianinas"; lvl = "alto"; info = "Antioxidantes naturais da fruta amazônica." },
        @{ n = "Energia rápida"; lvl = "fonte"; info = "Carboidrato de rápida absorção, comum no pré-treino." }
    ) @{ ca = 28; fe = 0.9; k = 110 } @(@{ l = "1 potinho (200g)"; g = 200 }, @{ l = "1 tigela média"; g = 300 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-cupuacu" "Cupuaçu, polpa crua" "frutas" 49 10.4 1.2 0.5 2.0 @(
        @{ n = "Vitamina C"; lvl = "alto"; info = "Fortalece imunidade e proteção antioxidante." },
        @{ n = "Potássio"; lvl = "fonte"; info = "Auxilia na hidratação e equilíbrio muscular." }
    ) @{ vitc = 33; k = 170; phos = 19; ca = 23 } $mFruta),

    (New-Extra "br-pitaya" "Pitaya rosa (fruta-do-dragão), crua" "frutas" 50 11.0 1.2 0.4 3.0 @(
        @{ n = "Betalaínas"; lvl = "alto"; info = "Antioxidantes responsáveis pela cor rosa vibrante." },
        @{ n = "Fibras"; lvl = "fonte"; info = "Sementes ricas em fibras que ajudam o intestino." },
        @{ n = "Magnésio"; lvl = "fonte"; info = "Importante para energia e músculos." }
    ) @{ mg = 40; vitc = 20; ca = 18; fe = 0.7 } @(@{ l = "1/2 unidade"; g = 110 }, @{ l = "1 unidade média"; g = 220 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-camu-camu" "Camu-camu, polpa crua" "frutas" 28 5.9 0.5 0.2 1.1 @(
        @{ n = "Vitamina C"; lvl = "altissimo"; info = "Uma das frutas com mais vitamina C do planeta." },
        @{ n = "Polifenóis"; lvl = "alto"; info = "Forte ação antioxidante natural." }
    ) @{ vitc = 1800; k = 84; ca = 15 } @(@{ l = "1 colher sopa"; g = 15 }, @{ l = "1 porção (50g)"; g = 50 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-seriguela" "Seriguela (ciriguela), crua" "frutas" 76 18.9 1.4 0.4 3.9 @(
        @{ n = "Vitamina C"; lvl = "alto"; info = "Reforça defesas e saúde da pele." },
        @{ n = "Fibras"; lvl = "fonte"; info = "Bom aporte de fibras em pequena porção." }
    ) @{ vitc = 28; ca = 27; k = 240; fe = 0.5 } @(@{ l = "5 unidades"; g = 60 }, @{ l = "10 unidades"; g = 120 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-graviola" "Graviola, polpa crua" "frutas" 62 15.8 0.8 0.2 1.9 @(
        @{ n = "Vitamina C"; lvl = "alto"; info = "Auxilia na imunidade e ação antioxidante." },
        @{ n = "Potássio"; lvl = "fonte"; info = "Importante para pressão arterial e músculos." }
    ) @{ vitc = 20; k = 278; mg = 21; ca = 14 } $mFruta),

    (New-Extra "br-pequi" "Pequi, polpa cozida" "frutas" 205 13.0 2.3 18.0 19.0 @(
        @{ n = "Vitamina A"; lvl = "altissimo"; info = "Riquíssimo em carotenoides para visão e pele." },
        @{ n = "Fibras"; lvl = "altissimo"; info = "Teor altíssimo de fibras alimentares." },
        @{ n = "Gorduras Boas"; lvl = "alto"; info = "Predomínio de ácido oleico (gordura monoinsaturada)." }
    ) @{ vita = 300; vitc = 78; fe = 1.4; zn = 1.8 } @(@{ l = "1 caroço (polpa)"; g = 15 }, @{ l = "3 caroços"; g = 45 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-jabuticaba" "Jabuticaba, crua" "frutas" 58 15.3 0.6 0.1 2.3 @(
        @{ n = "Antocianinas"; lvl = "altissimo"; info = "Concentradas principalmente na casca roxa escura." },
        @{ n = "Vitamina C"; lvl = "fonte"; info = "Contribui para imunidade e colágeno." }
    ) @{ vitc = 16; k = 130; ca = 8 } @(@{ l = "1 punhado (10 un)"; g = 60 }, @{ l = "1 xícara"; g = 130 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-umbu" "Umbu, cru" "frutas" 37 9.4 0.8 0.0 2.0 @(
        @{ n = "Vitamina C"; lvl = "alto"; info = "Fruta do cerrado/caatinga refrescante e rica em vitamina C." }
    ) @{ vitc = 24; ca = 12; k = 115 } $mFruta),

    (New-Extra "br-tamarindo" "Tamarindo, polpa" "frutas" 239 62.5 2.8 0.6 5.1 @(
        @{ n = "Potássio"; lvl = "alto"; info = "Ajuda no equilíbrio hídrico e muscular." },
        @{ n = "Magnésio"; lvl = "alto"; info = "Apoia nervos, músculos e energia." },
        @{ n = "Ferro"; lvl = "fonte"; info = "Bom mineral para saúde do sangue." }
    ) @{ k = 628; mg = 92; fe = 2.8; ca = 74; phos = 113; b1 = 0.43 } @(@{ l = "1 colher sopa"; g = 20 }, @{ l = "50 g"; g = 50 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-caju-fruta" "Caju, polpa crua (fruta)" "frutas" 43 10.3 1.0 0.3 1.7 @(
        @{ n = "Vitamina C"; lvl = "altissimo"; info = "Tem cerca de 4x mais vitamina C que a laranja." },
        @{ n = "Antioxidantes"; lvl = "alto"; info = "Rico em compostos fenólicos e carotenoides." }
    ) @{ vitc = 219; k = 124; ca = 1; mg = 10 } @(@{ l = "1 unidade média"; g = 80 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-maracuja" "Maracujá, polpa com sementes" "frutas" 68 12.3 2.0 2.1 1.1 @(
        @{ n = "Vitamina C"; lvl = "alto"; info = "Apoia imunidade e combate radicais livres." },
        @{ n = "Potássio"; lvl = "fonte"; info = "Equilíbrio eletrolítico e pressão." },
        @{ n = "Magnésio"; lvl = "fonte"; info = "Conhecido pelo efeito relaxante muscular." }
    ) @{ vitc = 20; k = 338; mg = 28; fe = 0.6; vita = 64 } @(@{ l = "1 unidade (polpa)"; g = 50 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-mirtilo" "Mirtilo (blueberry), cru" "frutas" 57 14.5 0.7 0.3 2.4 @(
        @{ n = "Antocianinas"; lvl = "altissimo"; info = "Associado à saúde cerebral, memória e visão." },
        @{ n = "Vitamina C"; lvl = "fonte"; info = "Reforço antioxidante diário." }
    ) @{ vitc = 10; k = 77; mn = 0.34 } @(@{ l = "1/2 xícara"; g = 75 }, @{ l = "1 xícara"; g = 150 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-framboesa" "Framboesa, crua" "frutas" 52 11.9 1.2 0.7 6.5 @(
        @{ n = "Fibras"; lvl = "alto"; info = "Excelente teor de fibras com poucas calorias." },
        @{ n = "Vitamina C"; lvl = "alto"; info = "Proteção antioxidante e imunidade." },
        @{ n = "Antocianinas"; lvl = "alto"; info = "Ação anti-inflamatória natural." }
    ) @{ vitc = 26; mn = 0.67; k = 151; mg = 22 } @(@{ l = "1/2 xícara"; g = 65 }, @{ l = "1 xícara"; g = 125 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-amora" "Amora-preta, crua" "frutas" 43 9.6 1.4 0.5 5.3 @(
        @{ n = "Antocianinas"; lvl = "altissimo"; info = "Fruta rica em antioxidantes naturais." },
        @{ n = "Fibras"; lvl = "alto"; info = "Baixo índice glicêmico e ótima saciedade." },
        @{ n = "Vitamina C"; lvl = "alto"; info = "Reforça imunidade e colágeno." }
    ) @{ vitc = 21; mn = 0.65; k = 162; ca = 29; mg = 20 } @(@{ l = "1 xícara"; g = 140 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-tapioca" "Tapioca (goma hidratada)" "raizes" 240 60.0 0.0 0.0 0.5 @(
        @{ n = "Energia rápida"; lvl = "alto"; info = "Sem glúten e de digestão leve — ótima combinada com proteína ou fibras." }
    ) @{ ca = 12; fe = 0.2 } @(@{ l = "2 colheres sopa"; g = 40 }, @{ l = "1 tapioca média"; g = 80 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-cuscuz" "Cuscuz de milho nordestino, cozido" "graos" 113 25.3 2.2 0.7 2.1 @(
        @{ n = "Energia limpa"; lvl = "fonte"; info = "Tradicional brasileiro sem glúten — combina muito bem com ovos, queijo ou carne." },
        @{ n = "Vitamina B1"; lvl = "fonte"; info = "Apoia o metabolismo energético." }
    ) @{ k = 45; mg = 14; b1 = 0.12; fe = 0.5 } @(@{ l = "2 colheres sopa"; g = 60 }, @{ l = "1 fatia média"; g = 100 }, @{ l = "1 prato (porção)"; g = 150 })),

    (New-Extra "br-pao-queijo" "Pão de queijo assado (tradicional)" "paes_pratos" 310 34.0 6.5 16.5 0.6 @(
        @{ n = "Cálcio"; lvl = "fonte"; info = "Derivado do queijo usado na receita." }
    ) @{ ca = 160; na = 480; phos = 135 } @(@{ l = "1 unidade peq."; g = 25 }, @{ l = "1 unidade média"; g = 45 }, @{ l = "3 unidades"; g = 135 })),

    (New-Extra "br-banana-terra" "Banana-da-terra, cozida" "frutas" 122 31.9 1.3 0.4 2.3 @(
        @{ n = "Potássio"; lvl = "alto"; info = "Excelente suporte contra cãibras e fadiga." },
        @{ n = "Vitamina A"; lvl = "fonte"; info = "Mais rica em carotenoides que a banana comum." },
        @{ n = "Vitamina B6"; lvl = "fonte"; info = "Apoia energia e sistema nervoso." }
    ) @{ k = 465; vita = 56; b6 = 0.24; mg = 32; vitc = 11 } @(@{ l = "1/2 unidade"; g = 75 }, @{ l = "1 unidade média"; g = 150 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-batata-doce-assada" "Batata-doce assada (sem óleo)" "raizes" 90 20.7 2.0 0.2 3.3 @(
        @{ n = "Betacaroteno"; lvl = "altissimo"; info = "Rica fonte de pró-vitamina A antioxidante." },
        @{ n = "Potássio"; lvl = "fonte"; info = "Equilíbrio eletrolítico para o dia e treinos." },
        @{ n = "Fibras"; lvl = "fonte"; info = "Energia gradual com boa saciedade." }
    ) @{ vita = 960; k = 475; vitc = 19; mg = 27; mn = 0.5 } @(@{ l = "1 unidade peq."; g = 100 }, @{ l = "1 unidade média"; g = 150 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-queijo-coalho" "Queijo coalho" "ovos_laticinios" 325 2.0 21.5 25.5 0.0 @(
        @{ n = "Cálcio"; lvl = "alto"; info = "Forte aporte mineral para ossos e dentes." },
        @{ n = "Proteína"; lvl = "alto"; info = "Boa densidade proteica para lanches ou acompanhamentos." },
        @{ n = "Vitamina B12"; lvl = "alto"; info = "Essencial para energia e disposição." }
    ) @{ ca = 680; phos = 420; zn = 3.2; na = 590 } @(@{ l = "1 fatia"; g = 30 }, @{ l = "1 espetinho"; g = 70 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-queijo-cottage" "Queijo cottage" "ovos_laticinios" 98 3.4 11.1 4.3 0.0 @(
        @{ n = "Proteína"; lvl = "alto"; info = "Baixa caloria com caseína de digestão lenta (ótimo para saciedade)." },
        @{ n = "Cálcio"; lvl = "fonte"; info = "Mineral essencial para estrutura óssea." },
        @{ n = "Selênio"; lvl = "fonte"; info = "Contribui para tireoide e imunidade." }
    ) @{ ca = 83; phos = 159; na = 364; k = 104 } @(@{ l = "1 colher sopa"; g = 25 }, @{ l = "2 colheres sopa"; g = 50 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-creme-ricota" "Creme de ricota leve" "ovos_laticinios" 140 3.0 10.0 9.5 0.0 @(
        @{ n = "Cálcio"; lvl = "fonte"; info = "Bom substituto mais leve para margarina ou requeijão." },
        @{ n = "Proteína"; lvl = "fonte"; info = "Proteína do soro do leite de fácil digestão." }
    ) @{ ca = 210; phos = 160; na = 240 } @(@{ l = "1 colher sopa"; g = 20 }, @{ l = "2 colheres sopa"; g = 40 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-iogurte-grego" "Iogurte grego natural (sem açúcar)" "ovos_laticinios" 97 3.9 9.0 5.0 0.0 @(
        @{ n = "Probióticos"; lvl = "alto"; info = "Culturas vivas benéficas para o intestino." },
        @{ n = "Proteína"; lvl = "fonte"; info = "Mais cremoso e com mais proteína que o iogurte comum." },
        @{ n = "Cálcio"; lvl = "fonte"; info = "Apoia ossos e dentes." }
    ) @{ ca = 100; phos = 135; k = 141; b2 = 0.28 } @(@{ l = "1 pote (100g)"; g = 100 }, @{ l = "1 pote (170g)"; g = 170 }, @{ l = "1 colher sopa"; g = 25 })),

    (New-Extra "br-kefir" "Kefir de leite natural" "ovos_laticinios" 60 4.5 3.3 3.2 0.0 @(
        @{ n = "Probióticos"; lvl = "altissimo"; info = "Fermentado vivo com dezenas de cepas boas para a microbiota." },
        @{ n = "Cálcio"; lvl = "fonte"; info = "Boa absorção mineral." },
        @{ n = "Vitamina B12"; lvl = "fonte"; info = "Energia e saúde do sistema nervoso." }
    ) @{ ca = 120; phos = 105; k = 150; mg = 12 } $mCopo),

    (New-Extra "br-pasta-amendoim" "Pasta de amendoim integral (sem açúcar)" "oleaginosas" 588 18.0 25.0 50.0 8.0 @(
        @{ n = "Gorduras Boas"; lvl = "alto"; info = "Energia densa e grande saciedade." },
        @{ n = "Proteína"; lvl = "alto"; info = "Ótima fonte proteica vegetal." },
        @{ n = "Magnésio"; lvl = "alto"; info = "Ajuda em recuperação muscular e energia." },
        @{ n = "Vitamina E"; lvl = "alto"; info = "Antioxidante natural." }
    ) @{ mg = 168; k = 649; phos = 335; zn = 2.8; b3 = 13.7; fe = 1.9 } $mCol),

    (New-Extra "br-chia" "Semente de chia" "oleaginosas" 486 42.1 16.5 30.7 34.4 @(
        @{ n = "Ômega-3"; lvl = "altissimo"; info = "Uma das maiores fontes vegetais de ômega-3 (ALA)." },
        @{ n = "Fibras"; lvl = "altissimo"; info = "Forma gel no estômago, regulando intestino e saciedade." },
        @{ n = "Cálcio"; lvl = "alto"; info = "Mais cálcio por grama que o leite." },
        @{ n = "Magnésio"; lvl = "alto"; info = "Fundamental para ossos, sono e energia." }
    ) @{ ca = 631; mg = 335; phos = 860; fe = 7.7; zn = 4.6; k = 407; mn = 2.7 } $mCol),

    (New-Extra "br-linhaca-dourada" "Linhaça dourada, semente" "oleaginosas" 534 28.9 18.3 42.2 27.3 @(
        @{ n = "Ômega-3"; lvl = "altissimo"; info = "Ação anti-inflamatória potente (triturar melhora a absorção)." },
        @{ n = "Fibras"; lvl = "altissimo"; info = "Excelente para o intestino e controle do colesterol." },
        @{ n = "Lignanas"; lvl = "altissimo"; info = "Antioxidantes naturais exclusivos em alta concentração." },
        @{ n = "Magnésio"; lvl = "alto"; info = "Apoia músculos e sistema nervoso." }
    ) @{ mg = 392; ca = 255; k = 813; phos = 642; fe = 5.7; zn = 4.3; b1 = 1.64 } $mCol),

    (New-Extra "br-semente-abobora" "Semente de abóbora torrada" "oleaginosas" 559 10.7 30.2 49.1 6.0 @(
        @{ n = "Magnésio"; lvl = "altissimo"; info = "Uma das melhores fontes naturais de magnésio." },
        @{ n = "Zinco"; lvl = "altissimo"; info = "Apoia imunidade, pele, cabelo e saúde hormonal." },
        @{ n = "Proteína"; lvl = "alto"; info = "30g de proteína a cada 100g!" },
        @{ n = "Ferro"; lvl = "alto"; info = "Excelente fonte vegetal de ferro." }
    ) @{ mg = 592; zn = 7.8; fe = 8.8; k = 809; phos = 1233; cu = 1.34; mn = 4.54 } $mCol),

    (New-Extra "br-semente-girassol" "Semente de girassol" "oleaginosas" 584 20.0 20.8 51.5 8.6 @(
        @{ n = "Vitamina E"; lvl = "altissimo"; info = "Altíssima concentração de vitamina E antioxidante." },
        @{ n = "Magnésio"; lvl = "alto"; info = "Apoia relaxamento muscular e metabolismo." },
        @{ n = "Selênio"; lvl = "alto"; info = "Mineral essencial para tireoide e imunidade." }
    ) @{ mg = 325; phos = 660; k = 645; fe = 5.3; zn = 5.0; b1 = 1.48; b6 = 1.35 } $mCol),

    (New-Extra "br-quinoa-cozida" "Quinoa, cozida" "graos" 120 21.3 4.4 1.9 2.8 @(
        @{ n = "Proteína completa"; lvl = "fonte"; info = "Contém todos os aminoácidos essenciais." },
        @{ n = "Magnésio"; lvl = "fonte"; info = "Boa contribuição para músculos e energia." },
        @{ n = "Manganês"; lvl = "alto"; info = "Apoia metabolismo e antioxidantes internos." }
    ) @{ mg = 64; fe = 1.5; phos = 152; k = 172; mn = 0.63; zn = 1.1 } @(@{ l = "1 colher sopa"; g = 25 }, @{ l = "1/2 xícara"; g = 90 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-granola-sa" "Granola tradicional sem açúcar" "graos" 420 58.0 11.0 16.0 9.5 @(
        @{ n = "Fibras"; lvl = "alto"; info = "Mistura de aveia, castanhas e sementes." },
        @{ n = "Gorduras Boas"; lvl = "fonte"; info = "Provenientes das oleaginosas." }
    ) @{ mg = 110; fe = 3.2; k = 320; phos = 290 } @(@{ l = "1 colher sopa"; g = 15 }, @{ l = "3 colheres sopa"; g = 45 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-whey-conc" "Whey Protein Concentrado (pó)" "ovos_laticinios" 395 10.0 78.0 5.5 0.0 @(
        @{ n = "Proteína"; lvl = "altissimo"; info = "Rápida absorção e rico em aminoácidos essenciais (BCAAs)." },
        @{ n = "Cálcio"; lvl = "alto"; info = "Apoia ossos e contração muscular." }
    ) @{ ca = 450; phos = 340; k = 490; na = 220 } @(@{ l = "1 scoop (30g)"; g = 30 }, @{ l = "2 scoops (60g)"; g = 60 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-whey-iso" "Whey Protein Isolado (pó)" "ovos_laticinios" 370 2.0 88.0 1.0 0.0 @(
        @{ n = "Proteína"; lvl = "altissimo"; info = "Altíssima pureza proteica com baixíssimo carbo e gordura." },
        @{ n = "Cálcio"; lvl = "alto"; info = "Naturalmente presente no soro do leite." }
    ) @{ ca = 420; k = 460; phos = 280; na = 200 } @(@{ l = "1 scoop (30g)"; g = 30 }, @{ l = "2 scoops (60g)"; g = 60 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-albumina" "Albumina em pó (clara de ovo)" "ovos_laticinios" 355 5.0 80.0 0.5 0.0 @(
        @{ n = "Proteína"; lvl = "altissimo"; info = "Proteína de absorção gradual, sem lactose." },
        @{ n = "Selênio"; lvl = "fonte"; info = "Presente naturalmente no ovo." }
    ) @{ na = 1100; k = 1000; phos = 100 } @(@{ l = "2 colheres sopa"; g = 30 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-tofu" "Tofu firme" "leguminosas" 144 2.8 15.8 8.7 2.3 @(
        @{ n = "Proteína"; lvl = "alto"; info = "Proteína vegetal completa à base de soja." },
        @{ n = "Cálcio"; lvl = "alto"; info = "Excelente fonte de cálcio vegetal." },
        @{ n = "Ferro"; lvl = "fonte"; info = "Apoia energia e oxigenação." }
    ) @{ ca = 350; fe = 2.7; mg = 58; phos = 190; zn = 1.6 } @(@{ l = "2 fatias (80g)"; g = 80 }, @{ l = "1 porção (120g)"; g = 120 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-edamame" "Edamame (soja verde cozida)" "leguminosas" 121 8.9 11.9 5.2 5.2 @(
        @{ n = "Proteína"; lvl = "alto"; info = "Lanche proteico vegetal prático." },
        @{ n = "Folato (B9)"; lvl = "altissimo"; info = "Ótimo aporte de vitamina B9." },
        @{ n = "Fibras"; lvl = "fonte"; info = "Promove saciedade." }
    ) @{ k = 436; mg = 64; ca = 63; fe = 2.3; phos = 169 } @(@{ l = "1/2 xícara"; g = 75 }, @{ l = "1 xícara"; g = 150 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-ora-pro-nobis" "Ora-pro-nóbis, folha crua" "verduras" 26 4.0 2.6 0.3 2.5 @(
        @{ n = "Ferro"; lvl = "alto"; info = "Planta brasileira famosa pelo teor de ferro e proteína vegetal." },
        @{ n = "Vitamina C"; lvl = "alto"; info = "Ajuda a absorver o ferro da própria folha." },
        @{ n = "Cálcio"; lvl = "fonte"; info = "Reforço mineral natural." }
    ) @{ fe = 3.6; vitc = 35; ca = 98; mg = 52; k = 310 } @(@{ l = "1 xícara folhas"; g = 40 }, @{ l = "1 prato refogado"; g = 90 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-palmito-pupunha" "Palmito pupunha em conserva" "verduras" 29 5.3 2.3 0.4 2.4 @(
        @{ n = "Potássio"; lvl = "fonte"; info = "Poucas calorias e bom mineral." },
        @{ n = "Fibras"; lvl = "fonte"; info = "Ótimo acompanhamento leve para saladas." }
    ) @{ k = 280; na = 380; phos = 52; ca = 38 } @(@{ l = "2 rodelas"; g = 50 }, @{ l = "1 xícara"; g = 100 })),

    (New-Extra "br-cacau-100" "Cacau em pó 100% (sem açúcar)" "bebidas_extras" 320 28.0 20.0 13.7 33.0 @(
        @{ n = "Polifenóis"; lvl = "altissimo"; info = "Altíssima concentração de flavanóis para circulação e foco." },
        @{ n = "Magnésio"; lvl = "altissimo"; info = "Uma das fontes mais ricas em magnésio." },
        @{ n = "Ferro"; lvl = "altissimo"; info = "Forte teor de ferro vegetal." },
        @{ n = "Fibras"; lvl = "altissimo"; info = "Quase 1/3 do peso é fibra natural." }
    ) @{ mg = 499; fe = 13.9; k = 1524; phos = 734; zn = 6.8; cu = 3.79; mn = 3.84 } @(@{ l = "1 colher chá"; g = 5 }, @{ l = "1 colher sopa"; g = 10 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-choc-70" "Chocolate amargo 70% cacau" "bebidas_extras" 598 46.0 7.8 42.6 10.9 @(
        @{ n = "Polifenóis"; lvl = "altissimo"; info = "Antioxidantes naturais do cacau." },
        @{ n = "Magnésio"; lvl = "alto"; info = "Apoia humor, energia e músculos." },
        @{ n = "Ferro"; lvl = "alto"; info = "Bom aporte mineral em pequenas porções." }
    ) @{ mg = 228; fe = 11.9; k = 715; phos = 308; zn = 3.3; cu = 1.77 } @(@{ l = "2 quadradinhos"; g = 15 }, @{ l = "1 fileira (25g)"; g = 25 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-mel" "Mel de abelha puro" "bebidas_extras" 304 82.4 0.3 0.0 0.2 @(
        @{ n = "Energia natural"; lvl = "alto"; info = "Carboidrato natural de rápida absorção." },
        @{ n = "Polifenóis"; lvl = "fonte"; info = "Pequenas doses de antioxidantes e enzimas naturais." }
    ) @{ k = 52; ca = 6; fe = 0.4; mg = 2 } @(@{ l = "1 colher chá"; g = 7 }, @{ l = "1 colher sopa"; g = 21 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-leite-coco" "Leite de coco tradicional" "gorduras" 190 3.0 1.8 19.5 0.0 @(
        @{ n = "Gorduras saturadas MCT"; lvl = "alto"; info = "Contém ácido láurico, energia de rápida metabolização." },
        @{ n = "Magnésio"; lvl = "fonte"; info = "Auxilia em músculos e energia." }
    ) @{ mg = 37; k = 220; phos = 96; fe = 1.6 } $mCol),

    (New-Extra "br-leite-aveia" "Bebida vegetal de aveia (sem açúcar)" "bebidas_extras" 45 7.0 1.0 1.5 0.8 @(
        @{ n = "Betaglucana"; lvl = "fonte"; info = "Fibra solúvel típica da aveia." }
    ) @{ ca = 120; k = 115 } $mCopo),

    (New-Extra "br-guarana-po" "Guaraná em pó (natural)" "bebidas_extras" 290 61.0 11.0 0.5 22.0 @(
        @{ n = "Cafeína natural"; lvl = "altissimo"; info = "Estimulante natural — usar em pequenas quantidades (1 colher chá)." },
        @{ n = "Polifenóis"; lvl = "alto"; info = "Rico em catequinas antioxidantes." },
        @{ n = "Fibras"; lvl = "altissimo"; info = "Alta densidade de fibras na semente moída." }
    ) @{ k = 320; mg = 65; fe = 2.0 } @(@{ l = "1/2 colher chá"; g = 2 }, @{ l = "1 colher chá"; g = 5 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-coco-seco" "Coco seco, polpa crua" "frutas" 354 15.2 3.3 33.5 9.0 @(
        @{ n = "Fibras"; lvl = "alto"; info = "Excelente para saciedade e intestino." },
        @{ n = "Manganês"; lvl = "alto"; info = "Apoia metabolismo energético." },
        @{ n = "Potássio"; lvl = "fonte"; info = "Equilíbrio eletrolítico." }
    ) @{ k = 356; mn = 1.5; fe = 2.4; mg = 32; phos = 113; zn = 1.1 } @(@{ l = "1 colher sopa ralado"; g = 10 }, @{ l = "1 pedaço"; g = 45 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-agua-coco" "Água de coco natural" "bebidas_extras" 19 3.7 0.7 0.2 1.1 @(
        @{ n = "Potássio"; lvl = "fonte"; info = "Hidratação natural excelente após calor ou exercícios." },
        @{ n = "Eletrólitos"; lvl = "alto"; info = "Baixa caloria com sódio e magnésio equilibrados." }
    ) @{ k = 250; mg = 25; ca = 24; na = 105; vitc = 2.4 } $mCopo),

    (New-Extra "br-cafe-coado" "Café coado sem açúcar" "bebidas_extras" 2 0.3 0.1 0.0 0.0 @(
        @{ n = "Polifenóis"; lvl = "alto"; info = "Principal fonte de antioxidantes do dia a dia brasileiro." },
        @{ n = "Cafeína natural"; lvl = "fonte"; info = "Apoia alerta e foco mental." }
    ) @{ k = 49; mg = 3; b3 = 0.2 } @(@{ l = "1 xícara café (50ml)"; g = 50 }, @{ l = "1 xícara média (150ml)"; g = 150 }, @{ l = "1 caneca (250ml)"; g = 250 })),

    (New-Extra "br-cha-verde" "Chá verde (infusão sem açúcar)" "bebidas_extras" 1 0.0 0.0 0.0 0.0 @(
        @{ n = "Polifenóis"; lvl = "alto"; info = "Rico em catequinas (EGCG) antioxidantes." }
    ) @{ k = 8; mn = 0.1 } @(@{ l = "1 xícara (200ml)"; g = 200 }, @{ l = "100 ml"; g = 100 })),

    (New-Extra "br-sardinha-lata" "Sardinha em lata em azeite (escorrida)" "peixes" 208 0.0 24.6 11.5 0.0 @(
        @{ n = "Ômega-3"; lvl = "altissimo"; info = "Excelente custo-benefício para saúde cerebral e cardíaca." },
        @{ n = "Vitamina B12"; lvl = "altissimo"; info = "Altíssimo teor de B12 natural." },
        @{ n = "Cálcio"; lvl = "alto"; info = "As espinhas comestíveis oferecem muito cálcio." },
        @{ n = "Selênio"; lvl = "altissimo"; info = "Super aporte para tireoide e imunidade." },
        @{ n = "Vitamina D"; lvl = "alto"; info = "Importante para ossos e defesas." }
    ) @{ ca = 382; phos = 490; k = 397; fe = 2.9; mg = 39; zn = 1.3; na = 307; b3 = 5.2 } @(@{ l = "1 unidade média"; g = 35 }, @{ l = "1 lata escorrida"; g = 84 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-atum-agua" "Atum sólido em água (escorrido)" "peixes" 116 0.0 25.5 0.8 0.0 @(
        @{ n = "Proteína"; lvl = "altissimo"; info = "Muito magro e prático para refeições rápidas." },
        @{ n = "Selênio"; lvl = "altissimo"; info = "Antioxidante essencial para a tireoide." },
        @{ n = "Vitamina B12"; lvl = "alto"; info = "Sustenta energia e sistema nervoso." },
        @{ n = "Ômega-3"; lvl = "fonte"; info = "Contribui para saúde cardiovascular." }
    ) @{ k = 237; phos = 217; na = 338; mg = 27; fe = 1.5; b3 = 13.3 } @(@{ l = "2 colheres sopa"; g = 40 }, @{ l = "1 lata escorrida"; g = 120 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-salmao-grelhado" "Salmão grelhado (sem óleo)" "peixes" 206 0.0 22.1 12.4 0.0 @(
        @{ n = "Ômega-3"; lvl = "altissimo"; info = "Rica fonte marinha de EPA e DHA." },
        @{ n = "Vitamina D"; lvl = "altissimo"; info = "Suporte importante para ossos e imunidade." },
        @{ n = "Selênio"; lvl = "alto"; info = "Proteção antioxidante e tireoide." },
        @{ n = "Vitamina B12"; lvl = "alto"; info = "Energia e saúde neurológica." }
    ) @{ k = 384; phos = 252; mg = 30; b3 = 8.0; b6 = 0.64; b1 = 0.28 } @(@{ l = "1 filé peq."; g = 90 }, @{ l = "1 filé médio"; g = 130 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-tilapia-grelhada" "Tilápia, filé grelhado" "peixes" 128 0.0 26.2 2.7 0.0 @(
        @{ n = "Proteína"; lvl = "altissimo"; info = "Peixe branco leve e de fácil digestão." },
        @{ n = "Selênio"; lvl = "altissimo"; info = "Forte aliado da tireoide e imunidade." },
        @{ n = "Vitamina B12"; lvl = "alto"; info = "Apoia disposição e sistema nervoso." }
    ) @{ k = 380; phos = 204; mg = 34; b3 = 4.7; b12 = 1.9 } @(@{ l = "1 filé peq."; g = 90 }, @{ l = "1 filé médio"; g = 130 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-aveia-flocos" "Aveia em flocos grossos" "graos" 389 66.3 13.9 6.9 10.6 @(
        @{ n = "Fibras (Betaglucana)"; lvl = "alto"; info = "Ajuda a reduzir colesterol e dá saciedade prolongada." },
        @{ n = "Magnésio"; lvl = "alto"; info = "Importante para energia e músculos." },
        @{ n = "Manganês"; lvl = "altissimo"; info = "Participa do metabolismo e defesas antioxidantes." },
        @{ n = "Ferro"; lvl = "alto"; info = "Bom aporte de ferro vegetal." }
    ) @{ mg = 177; fe = 4.7; phos = 523; k = 429; zn = 4.0; mn = 4.9; b1 = 0.76 } @(@{ l = "1 colher sopa"; g = 15 }, @{ l = "3 colheres sopa"; g = 45 }, @{ l = "1/2 xícara"; g = 40 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-feijao-verde" "Feijão-verde (feijão-de-corda), cozido" "leguminosas" 102 18.0 6.8 0.6 5.2 @(
        @{ n = "Folato (B9)"; lvl = "alto"; info = "Clássico nordestino rico em vitaminas do complexo B." },
        @{ n = "Fibras"; lvl = "fonte"; info = "Auxilia no trânsito intestinal e saciedade." },
        @{ n = "Potássio"; lvl = "fonte"; info = "Bom aporte mineral." }
    ) @{ k = 278; mg = 53; fe = 2.0; phos = 112; ca = 24 } @(@{ l = "1 colher sopa"; g = 20 }, @{ l = "1 concha"; g = 86 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-macaxeira-cozida" "Mandioca (aipim/macaxeira), cozida sem sal" "raizes" 125 30.1 0.6 0.3 1.6 @(
        @{ n = "Energia limpa"; lvl = "alto"; info = "Raiz brasileira sem glúten, fonte de carboidrato versátil." },
        @{ n = "Vitamina C"; lvl = "fonte"; info = "Preserva parte da vitamina C mesmo cozida." }
    ) @{ k = 211; vitc = 15; ca = 19; mg = 16; phos = 22 } @(@{ l = "1 pedaço médio"; g = 100 }, @{ l = "2 pedaços peq."; g = 120 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-carne-sol" "Carne-de-sol grelhada" "carnes" 218 0.0 34.2 8.2 0.0 @(
        @{ n = "Proteína"; lvl = "altissimo"; info = "Muito rica em proteínas — atenção ao teor de sódio." },
        @{ n = "Vitamina B12"; lvl = "alto"; info = "Sustenta energia e sistema nervoso." },
        @{ n = "Zinco"; lvl = "alto"; info = "Essencial para imunidade e síntese muscular." }
    ) @{ fe = 2.8; zn = 4.9; na = 1480; k = 280; phos = 210 } @(@{ l = "1 porção peq."; g = 80 }, @{ l = "1 bife médio"; g = 120 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-ovo-cozido" "Ovo de galinha inteiro, cozido" "ovos_laticinios" 146 0.6 13.3 9.5 0.0 @(
        @{ n = "Colina"; lvl = "alto"; info = "Fundamental para memória, foco e saúde do fígado." },
        @{ n = "Vitamina B12"; lvl = "alto"; info = "Energia e proteção neurológica." },
        @{ n = "Selênio"; lvl = "alto"; info = "Antioxidante importante para a tireoide." },
        @{ n = "Vitamina D"; lvl = "fonte"; info = "Presente na gema; apoia ossos e imunidade." }
    ) @{ ca = 49; fe = 1.5; phos = 172; k = 126; zn = 1.1; vita = 149; b2 = 0.45 } @(@{ l = "1 unidade"; g = 50 }, @{ l = "2 unidades"; g = 100 }, @{ l = "3 unidades"; g = 150 })),

    (New-Extra "br-pao-frances" "Pão francês (cacetinho/pão de sal)" "paes_pratos" 300 58.6 8.0 3.1 2.3 @(
        @{ n = "Energia rápida"; lvl = "alto"; info = "Combina bem com ovos, queijo ou frango para equilibrar macros." }
    ) @{ na = 648; fe = 1.0; ca = 16; phos = 95; b1 = 0.12 } @(@{ l = "1/2 pão"; g = 25 }, @{ l = "1 unidade (50g)"; g = 50 }, @{ l = "2 unidades"; g = 100 })),

    (New-Extra "br-arroz-feijao" "Arroz branco com feijão carioca (2:1)" "paes_pratos" 110 21.8 3.2 0.5 3.4 @(
        @{ n = "Proteína completa"; lvl = "fonte"; info = "A dupla brasileira une metionina (arroz) e lisina (feijão)!" },
        @{ n = "Folato (B9)"; lvl = "fonte"; info = "Vindo do feijão cozido." },
        @{ n = "Fibras"; lvl = "fonte"; info = "Apoia saciedade e intestino." }
    ) @{ fe = 0.7; mg = 19; k = 108; phos = 46; zn = 0.6 } @(@{ l = "1 porção peq."; g = 120 }, @{ l = "1 prato médio"; g = 200 }, @{ l = "1 prato cheio"; g = 300 })),

    (New-Extra "br-feijoada-light" "Feijoada caseira (feijão preto + carnes magras)" "paes_pratos" 128 11.4 10.6 4.4 5.5 @(
        @{ n = "Ferro"; lvl = "alto"; info = "Combinação de feijão preto e carne." },
        @{ n = "Fibras"; lvl = "fonte"; info = "Alta presença de fibras do feijão preto." },
        @{ n = "Proteína"; lvl = "fonte"; info = "Bom aporte proteico na versão mais magra." }
    ) @{ fe = 2.1; mg = 38; k = 320; zn = 1.8; na = 420 } @(@{ l = "1 concha"; g = 130 }, @{ l = "2 conchas"; g = 260 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-baião-dois" "Baião de dois caseiro" "paes_pratos" 152 20.5 7.4 4.3 3.2 @(
        @{ n = "Proteína completa"; lvl = "fonte"; info = "Arroz, feijão-de-corda e queijo coalho." },
        @{ n = "Cálcio"; lvl = "fonte"; info = "Aporte vindo do queijo coalho." }
    ) @{ ca = 120; fe = 1.2; k = 190; na = 360 } @(@{ l = "1 porção peq."; g = 130 }, @{ l = "1 prato médio"; g = 220 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-farofa-mandioca" "Farofa de mandioca tradicional" "paes_pratos" 406 80.2 2.1 8.8 6.4 @(
        @{ n = "Fibras"; lvl = "alto"; info = "Boa quantidade de fibras da farinha de mandioca." }
    ) @{ ca = 52; fe = 1.1; mg = 34; k = 280 } @(@{ l = "1 colher sopa"; g = 15 }, @{ l = "2 colheres sopa"; g = 30 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-moqueca-peixe" "Moqueca de peixe caseira" "paes_pratos" 112 3.8 13.5 4.8 1.2 @(
        @{ n = "Selênio"; lvl = "alto"; info = "Aporte mineral do peixe branco ou frutos do mar." },
        @{ n = "Vitamina A"; lvl = "alto"; info = "Rica em carotenoides quando feita com azeite de dendê e pimentões." },
        @{ n = "Proteína"; lvl = "fonte"; info = "Refeição proteica leve." }
    ) @{ k = 290; phos = 175; vita = 160; vitc = 18; na = 340 } @(@{ l = "1 concha/porção"; g = 160 }, @{ l = "1 prato médio"; g = 240 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-vinagrete" "Vinagrete brasileiro (tomate, cebola, pimentão)" "verduras" 32 4.8 0.8 1.1 1.2 @(
        @{ n = "Licopeno"; lvl = "fonte"; info = "Antioxidante natural vindo do tomate." },
        @{ n = "Vitamina C"; lvl = "alto"; info = "Pimentão e tomate crus preservam vitamina C." }
    ) @{ vitc = 28; k = 180; na = 140 } @(@{ l = "1 colher sopa"; g = 20 }, @{ l = "3 colheres sopa"; g = 60 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-azeite-extravirgem" "Azeite de oliva extravirgem" "gorduras" 884 0.0 0.0 100.0 0.0 @(
        @{ n = "Gorduras Boas"; lvl = "altissimo"; info = "Rico em ácido oleico (ômega-9) amigo do coração." },
        @{ n = "Polifenóis"; lvl = "altissimo"; info = "Antioxidantes naturais poderosos contra inflamação." },
        @{ n = "Vitamina E"; lvl = "altissimo"; info = "Proteção antioxidante natural." }
    ) @{ fe = 0.6; na = 2 } @(@{ l = "1 colher chá"; g = 5 }, @{ l = "1 colher sopa"; g = 13 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-pasta-gergelim" "Tahine (pasta de gergelim)" "oleaginosas" 595 21.2 17.0 53.8 9.3 @(
        @{ n = "Cálcio"; lvl = "altissimo"; info = "Excelente fonte vegetal de cálcio." },
        @{ n = "Gorduras Boas"; lvl = "alto"; info = "Gorduras insaturadas para o coração." },
        @{ n = "Ferro"; lvl = "alto"; info = "Forte aporte mineral." }
    ) @{ ca = 426; fe = 9.0; mg = 95; phos = 732; zn = 4.6; cu = 1.61 } $mCol),

    (New-Extra "br-levedura-nutricional" "Levedura nutricional (em flocos)" "bebidas_extras" 350 34.0 50.0 5.0 22.0 @(
        @{ n = "Vitaminas do Complexo B"; lvl = "altissimo"; info = "Energia celular e ótimo tempero sabor queijo." },
        @{ n = "Proteína"; lvl = "altissimo"; info = "Metade do peso é proteína vegetal." },
        @{ n = "Fibras"; lvl = "altissimo"; info = "Rica em betaglucanas benéficas para a imunidade." }
    ) @{ b1 = 9.6; b2 = 9.6; b3 = 46; b6 = 9.6; zn = 22; k = 2000; fe = 5.0 } @(@{ l = "1 colher sopa"; g = 8 }, @{ l = "2 colheres sopa"; g = 16 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-pimenta-biquinho" "Pimenta biquinho (sem ardência)" "verduras" 30 6.5 1.1 0.2 2.4 @(
        @{ n = "Vitamina C"; lvl = "altissimo"; info = "Muito rica em antioxidantes naturais." }
    ) @{ vitc = 95; k = 210 } @(@{ l = "1 colher sopa"; g = 15 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-curcuma" "Cúrcuma (açafrão-da-terra) em pó" "bebidas_extras" 312 67.1 9.7 3.3 22.7 @(
        @{ n = "Curcumina"; lvl = "altissimo"; info = "Potente composto anti-inflamatório e antioxidante natural." },
        @{ n = "Ferro"; lvl = "altissimo"; info = "Alta concentração mineral na especiaria." },
        @{ n = "Manganês"; lvl = "altissimo"; info = "Apoia enzimas antioxidantes do corpo." }
    ) @{ fe = 55; mn = 19.8; k = 2080; mg = 208; vitc = 25 } @(@{ l = "1 pitada (1g)"; g = 1 }, @{ l = "1 colher chá"; g = 3 }, @{ l = "1 colher sopa"; g = 9 })),

    (New-Extra "br-canela-po" "Canela em pó" "bebidas_extras" 247 80.6 4.0 1.2 53.1 @(
        @{ n = "Polifenóis"; lvl = "altissimo"; info = "Especiaria antioxidante que harmoniza com frutas e aveia." },
        @{ n = "Cálcio"; lvl = "altissimo"; info = "Muito concentrada em minerais (usada em pequenas pitadas)." },
        @{ n = "Manganês"; lvl = "altissimo"; info = "Apoia metabolismo energético." }
    ) @{ ca = 1002; fe = 8.3; mn = 17.5; k = 431; mg = 60 } @(@{ l = "1 pitada (1g)"; g = 1 }, @{ l = "1 colher chá"; g = 3 }, @{ l = "1 colher sopa"; g = 8 })),

    (New-Extra "br-gergelim" "Semente de gergelim integral" "oleaginosas" 573 23.4 17.7 49.7 11.8 @(
        @{ n = "Cálcio"; lvl = "altissimo"; info = "Mais de 900mg de cálcio a cada 100g." },
        @{ n = "Magnésio"; lvl = "alto"; info = "Apoia ossos, sono e energia." },
        @{ n = "Ferro"; lvl = "altissimo"; info = "Rica fonte mineral." }
    ) @{ ca = 975; mg = 351; fe = 14.6; zn = 7.8; phos = 629; cu = 4.08 } $mCol),

    (New-Extra "br-amendoa-tostada" "Amêndoa torrada sem sal" "oleaginosas" 579 21.6 21.2 49.9 12.5 @(
        @{ n = "Vitamina E"; lvl = "altissimo"; info = "Excelente proteção antioxidante para pele e células." },
        @{ n = "Magnésio"; lvl = "alto"; info = "Apoia relaxamento muscular e sistema nervoso." },
        @{ n = "Gorduras Boas"; lvl = "alto"; info = "Gorduras monoinsaturadas protetoras do coração." },
        @{ n = "Cálcio"; lvl = "alto"; info = "Uma das oleaginosas com mais cálcio." }
    ) @{ ca = 269; mg = 270; phos = 481; k = 733; fe = 3.7; zn = 3.1 } @(@{ l = "10 unidades"; g = 12 }, @{ l = "1 punhado"; g = 25 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-noz-pecan" "Noz-pecã" "oleaginosas" 691 13.9 9.2 72.0 9.6 @(
        @{ n = "Gorduras Boas"; lvl = "altissimo"; info = "Ótima saciedade e saúde cardiovascular." },
        @{ n = "Manganês"; lvl = "altissimo"; info = "Mineral essencial para antioxidantes naturais." },
        @{ n = "Polifenóis"; lvl = "alto"; info = "Alta capacidade antioxidante entre as nozes." }
    ) @{ mn = 4.5; mg = 121; zn = 4.5; phos = 277; k = 410; b1 = 0.66 } @(@{ l = "5 metades"; g = 12 }, @{ l = "1 punhado"; g = 25 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-pistache" "Pistache torrado sem sal" "oleaginosas" 560 27.2 20.2 45.3 10.6 @(
        @{ n = "Vitamina B6"; lvl = "altissimo"; info = "Apoia metabolismo de proteínas e neurotransmissores." },
        @{ n = "Potássio"; lvl = "alto"; info = "Excelente para equilíbrio muscular e pressão." },
        @{ n = "Gorduras Boas"; lvl = "alto"; info = "Saúde do coração e saciedade." }
    ) @{ k = 1025; b6 = 1.7; phos = 490; mg = 121; fe = 3.9; b1 = 0.87 } @(@{ l = "1 punhado (com casca)"; g = 30 }, @{ l = "1 colher sopa"; g = 15 }, @{ l = "100 g"; g = 100 })),

    (New-Extra "br-aveia-farelo" "Farelo de aveia" "graos" 246 66.2 17.3 7.0 15.4 @(
        @{ n = "Fibras (Betaglucana)"; lvl = "altissimo"; info = "Ainda mais concentrado em fibras solúveis que a aveia em flocos." },
        @{ n = "Magnésio"; lvl = "alto"; info = "Energia e relaxamento muscular." },
        @{ n = "Proteína"; lvl = "fonte"; info = "17g de proteína por 100g." }
    ) @{ mg = 235; phos = 734; fe = 5.4; zn = 3.1; k = 566; mn = 5.6 } $mCol)
)

foreach ($ex in $extras) {
    [void]$catalog.Add($ex)
}

$outputObj = [ordered]@{
    version = "1.0"
    source  = "TACO (4ª ed. NEPA/UNICAMP) + Catálogo Curado Brasil"
    count   = $catalog.Count
    foods   = $catalog
}

$outDir = Split-Path -Parent $OutputPath
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}

$jsonOut = $outputObj | ConvertTo-Json -Depth 7 -Compress
[System.IO.File]::WriteAllText($OutputPath, $jsonOut, (New-Object System.Text.UTF8Encoding $false))

$sizeKb = [math]::Round(((Get-Item $OutputPath).Length / 1024), 1)
Write-Output "OK! Generated $($catalog.Count) foods -> $OutputPath ($sizeKb KB)"
