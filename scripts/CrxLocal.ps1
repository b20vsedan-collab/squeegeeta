# The CR-X's packs after V29, which live on this PC only (no model files in git): one row each, newest last.
# A row is put in when the pack before it is what launcher\own-cars has, by hash; the folder it replaces is kept beside it.
$script:sqCrxLocal = @(
    @{
        Name = 'V30'; Folder = 'CRX-V30\pack30'; Backup = 'own-cars-before-crx-v30'
        From = '21BAF893C6318D9CB2E05DACF653BD863D28ADB037BF36043844A6728390D606'   # own-cars.txt of V29
        Files = [ordered]@{
            'own-cars.txt'  = '3CC4A4E50ED539C8BCFAA3F8B83A2F092BCEB42A1069E807BF0EF0E826638800'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
            'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin'       = '89F713C6DC7CFD996760049750F96F377F1D375859699DB1EFCA5A3B134A89CF'
        }
    }
    @{
        Name = 'V31'; Folder = 'CRX-V31\pack31'; Backup = 'own-cars-before-crx-v31'
        From = '3CC4A4E50ED539C8BCFAA3F8B83A2F092BCEB42A1069E807BF0EF0E826638800'   # own-cars.txt of V30
        Files = [ordered]@{
            'own-cars.txt'  = 'D8B52A110BCDE8050F5DCF238DF1297068392E870A2072CC6EA6E46B4326310A'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
            'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin'       = 'A7769C89D56A969297B24993F8442D84A21C73D721F8639BDAA10921EA7B6899'
        }
    }
    @{
        Name = 'V32'; Folder = 'CRX-V32\pack32'; Backup = 'own-cars-before-crx-v32'
        From = 'D8B52A110BCDE8050F5DCF238DF1297068392E870A2072CC6EA6E46B4326310A'   # own-cars.txt of V31
        Files = [ordered]@{
            'own-cars.txt'  = '04EDD127051C77428DB30B8C17348CC246C71F8E7939EEFCEB322D569EE93538'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
            'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin'       = 'C1E1A4C1340584B4853023BE685739B6BA2996A385FCA7879C41593A03745CD4'
        }
    }
    @{
        Name = 'V33'; Folder = 'CRX-V33\pack33'; Backup = 'own-cars-before-crx-v33'
        From = '04EDD127051C77428DB30B8C17348CC246C71F8E7939EEFCEB322D569EE93538'   # own-cars.txt of V32
        Files = [ordered]@{
            'own-cars.txt'  = '135D9374CAC7048855C0FA8D1A15ABDED5FC82BC79AA6EA1F88EA5A52FCE6759'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
            'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin'       = '97897E3A87A1CA7233E59C37B33DF54A1C3280C901C2D1E1771F14ADA1D04978'
        }
    }
    @{
        Name = 'V34'; Folder = 'CRX-V34\pack34'; Backup = 'own-cars-before-crx-v34'
        From = '135D9374CAC7048855C0FA8D1A15ABDED5FC82BC79AA6EA1F88EA5A52FCE6759'   # own-cars.txt of V33
        Files = [ordered]@{
            'own-cars.txt'  = 'FA056320F5DDCE703C27FF601A3E7BA776608F789B19D4342A4216FACA89D7C0'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
            'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin'       = '3E3B3F9C086DC41BC27C49BEF317CF1CF26FCCDF37A3EDF2F73C500885B325D9'
        }
    }
    @{
        Name = 'V35'; Folder = 'CRX-V35\pack35'; Backup = 'own-cars-before-crx-v35'
        From = 'FA056320F5DDCE703C27FF601A3E7BA776608F789B19D4342A4216FACA89D7C0'   # own-cars.txt of V34
        Files = [ordered]@{
            'own-cars.txt'  = 'AA294694FD4CCABF2C5EB38C5F6E7DA29E778ECA98C3570505FB6FC1C26F1B44'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
            'own-packs.txt' = 'D8B83DA2C542E37B31B79A723BFE0DFC0E31C399960E8562C6256B6488925795'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin'       = '201CDCFC96E00E00140E0904EF70A30E29365118CD804AD3059D9CFB18E8E64F'
        }
    }
    @{
        Name = 'R34 V1'; Folder = 'r34-v1\packs-verified'; Backup = 'own-cars-before-r34-v1'
        From = 'AA294694FD4CCABF2C5EB38C5F6E7DA29E778ECA98C3570505FB6FC1C26F1B44'
        # Guard actual CBR and vehicleinfo payloads as well as the redirect list.
        FromFiles = @{
            'own.bin' = '201CDCFC96E00E00140E0904EF70A30E29365118CD804AD3059D9CFB18E8E64F'
            'own-packs.bin' = 'D922410F9E43A439920343E1B97D9B573750B47EF9C99C52172CB404EF3AD652'
        }
        Files = [ordered]@{
            'own-cars.txt'  = 'B6117F3FFE0AB8CEB8B5C6B064E4D7522D3E3B77BD32738CAA8237CCC8E52ED4'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = '8DE3089862D0F090FF50E8A2CFA882EDEC1B3C9171B4C8FA30A0B627F98FBDF8'
            'own-packs.txt' = 'FD2406BEDD2E8E7EE91E4060723873CB7B608D63EEE634D44AF71D6F724A722F'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin'       = '446D20D725B7A243B6C7C36B5CAB6A2954A072D47BCCE4A9999A35FB1B263A7C'
        }
    }
    @{
        Name = 'CBR600RR V2'; Folder = 'cbr-v2\packs'; Backup = 'own-cars-before-cbr-v2'
        From = 'B6117F3FFE0AB8CEB8B5C6B064E4D7522D3E3B77BD32738CAA8237CCC8E52ED4'   # own-cars.txt of R34 V1
        Files = [ordered]@{
            'own-cars.txt'    = 'F60B9136A0407560E3AABF6A87549B24AD8947639DFEF23A14BEB03867F9EBC1'
            'own-names.txt'   = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin'   = '44DFEF4F44E7B9890A5AC149939AB3B3DCAC0DC73E579F56282A1B60884974C1'
            'own-packs.txt'   = '95AF1740FBEC883952F29C308F0322653E6693A69E10557C01099F71A04C34DD'
            'own-picture.bin' = 'CDB52941AAFA2D4002EAE34A18C37603F7C4B5C08D4B480D01258BD93327175E'
            'own-seats.txt'   = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin'         = '6354065960C7B685F20B93C8700284B0DBA7481FD2EC7D2815FE15A1DA7D9881'
        }
    }
    @{
        Name = 'R34 V2'; Folder = 'r34-v2\packs'; Backup = 'own-cars-before-r34-v2'
        From = 'F60B9136A0407560E3AABF6A87549B24AD8947639DFEF23A14BEB03867F9EBC1'   # CBR600RR V2
        FromFiles = @{
            'own-cars.txt' = 'F60B9136A0407560E3AABF6A87549B24AD8947639DFEF23A14BEB03867F9EBC1'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = '44DFEF4F44E7B9890A5AC149939AB3B3DCAC0DC73E579F56282A1B60884974C1'
            'own-packs.txt' = '95AF1740FBEC883952F29C308F0322653E6693A69E10557C01099F71A04C34DD'
            'own-picture.bin' = 'CDB52941AAFA2D4002EAE34A18C37603F7C4B5C08D4B480D01258BD93327175E'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin' = '6354065960C7B685F20B93C8700284B0DBA7481FD2EC7D2815FE15A1DA7D9881'
        }
        Files = [ordered]@{
            'own-cars.txt' = 'EB40B883237E35AF63085CA4947C2709F1BA5601498B3A9017D9CB54416A9469'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = '8054B2D1B94AA720F70A4E35B162F53424BFF7EA6A0D547483BDD0028F5E11DC'
            'own-packs.txt' = '1D40F59585ED9CE277E219B0ABA57987D89133A704EE00C6923279C43C87CCD2'
            'own-picture.bin' = 'CDB52941AAFA2D4002EAE34A18C37603F7C4B5C08D4B480D01258BD93327175E'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin' = 'FB12FB7B8CC3306F4E3C392B194949519CA596CDEE00F21FC77703BA33EBC0B0'
        }
    }
    @{
        Name = 'R34 V3'; Folder = 'r34-v3\packs'; Backup = 'own-cars-before-r34-v3'
        From = 'EB40B883237E35AF63085CA4947C2709F1BA5601498B3A9017D9CB54416A9469'   # R34 V2
        FromFiles = @{
            'own-cars.txt' = 'EB40B883237E35AF63085CA4947C2709F1BA5601498B3A9017D9CB54416A9469'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = '8054B2D1B94AA720F70A4E35B162F53424BFF7EA6A0D547483BDD0028F5E11DC'
            'own-packs.txt' = '1D40F59585ED9CE277E219B0ABA57987D89133A704EE00C6923279C43C87CCD2'
            'own-picture.bin' = 'CDB52941AAFA2D4002EAE34A18C37603F7C4B5C08D4B480D01258BD93327175E'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin' = 'FB12FB7B8CC3306F4E3C392B194949519CA596CDEE00F21FC77703BA33EBC0B0'
        }
        Files = [ordered]@{
            'own-cars.txt' = 'F078FFF39839A88A633A13851679D447518C85A55487FCBFB4EFAAC7ECBE35BA'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'C9D68C0BA0F1D941379C2A89AAC2890F908ADE6EFDDA0D7B5C2C805B33D4F5F5'
            'own-packs.txt' = '085D8D0D81E63BC4EA7BC3106DC078EEE9ACD8EB129E85FFEBAA7D63A44CE362'
            'own-picture.bin' = 'CDB52941AAFA2D4002EAE34A18C37603F7C4B5C08D4B480D01258BD93327175E'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin' = 'EE8D28C32B43D41F60426E5C4C4A4C8E26D240CF8CFFE41FDE5FF2B5EF1ACA71'
        }
    }
    @{
        Name = 'R34 V4'; Folder = 'r34-v4\packs'; Backup = 'own-cars-before-r34-v4'
        From = 'F078FFF39839A88A633A13851679D447518C85A55487FCBFB4EFAAC7ECBE35BA'   # R34 V3
        FromFiles = @{
            'own-cars.txt' = 'F078FFF39839A88A633A13851679D447518C85A55487FCBFB4EFAAC7ECBE35BA'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'C9D68C0BA0F1D941379C2A89AAC2890F908ADE6EFDDA0D7B5C2C805B33D4F5F5'
            'own-packs.txt' = '085D8D0D81E63BC4EA7BC3106DC078EEE9ACD8EB129E85FFEBAA7D63A44CE362'
            'own-picture.bin' = 'CDB52941AAFA2D4002EAE34A18C37603F7C4B5C08D4B480D01258BD93327175E'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin' = 'EE8D28C32B43D41F60426E5C4C4A4C8E26D240CF8CFFE41FDE5FF2B5EF1ACA71'
        }
        Files = [ordered]@{
            'own-cars.txt' = '5EA77D446CD612A1324A54F6DC31FCA0AF7FC33D3FDB65B2D9353FB53396FBEA'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'C9D68C0BA0F1D941379C2A89AAC2890F908ADE6EFDDA0D7B5C2C805B33D4F5F5'
            'own-packs.txt' = '085D8D0D81E63BC4EA7BC3106DC078EEE9ACD8EB129E85FFEBAA7D63A44CE362'
            'own-picture.bin' = 'CDB52941AAFA2D4002EAE34A18C37603F7C4B5C08D4B480D01258BD93327175E'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin' = 'C88E8F3CA684C6DED707F11F0FE3424F75B7AD4FCDBA1D4C29394361F70DB8AF'
        }
    }
    @{
        Name = 'R34 V5'; Folder = 'r34-v5\packs'; Backup = 'own-cars-before-r34-v5'
        From = '5EA77D446CD612A1324A54F6DC31FCA0AF7FC33D3FDB65B2D9353FB53396FBEA'   # R34 V4
        FromFiles = @{
            'own-cars.txt' = '5EA77D446CD612A1324A54F6DC31FCA0AF7FC33D3FDB65B2D9353FB53396FBEA'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'C9D68C0BA0F1D941379C2A89AAC2890F908ADE6EFDDA0D7B5C2C805B33D4F5F5'
            'own-packs.txt' = '085D8D0D81E63BC4EA7BC3106DC078EEE9ACD8EB129E85FFEBAA7D63A44CE362'
            'own-picture.bin' = 'CDB52941AAFA2D4002EAE34A18C37603F7C4B5C08D4B480D01258BD93327175E'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin' = 'C88E8F3CA684C6DED707F11F0FE3424F75B7AD4FCDBA1D4C29394361F70DB8AF'
        }
        Files = [ordered]@{
            'own-cars.txt' = '05257D5FE77098777F3423D790F1A861C217A866F75727FFE558EFD81AA03A2F'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'C9D68C0BA0F1D941379C2A89AAC2890F908ADE6EFDDA0D7B5C2C805B33D4F5F5'
            'own-packs.txt' = '085D8D0D81E63BC4EA7BC3106DC078EEE9ACD8EB129E85FFEBAA7D63A44CE362'
            'own-picture.bin' = 'CDB52941AAFA2D4002EAE34A18C37603F7C4B5C08D4B480D01258BD93327175E'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin' = '051F398337CB2CAC29FA6350706C7109F33D32246AEE5BB7A473D50D51AD1AD1'
        }
    }
    @{
        Name = 'CBR600RR V3'; Folder = 'cbr-v3\packs'; Backup = 'own-cars-before-cbr-v3'
        From = '05257D5FE77098777F3423D790F1A861C217A866F75727FFE558EFD81AA03A2F'   # R34 V5
        FromFiles = @{
            'own-cars.txt' = '05257D5FE77098777F3423D790F1A861C217A866F75727FFE558EFD81AA03A2F'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = 'C9D68C0BA0F1D941379C2A89AAC2890F908ADE6EFDDA0D7B5C2C805B33D4F5F5'
            'own-packs.txt' = '085D8D0D81E63BC4EA7BC3106DC078EEE9ACD8EB129E85FFEBAA7D63A44CE362'
            'own-picture.bin' = 'CDB52941AAFA2D4002EAE34A18C37603F7C4B5C08D4B480D01258BD93327175E'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin' = '051F398337CB2CAC29FA6350706C7109F33D32246AEE5BB7A473D50D51AD1AD1'
        }
        Files = [ordered]@{
            'own-cars.txt' = '21B2EC02F0C71E4C48C2501DCDFDD25AE127848FA2B8ED644D8D4790A1697249'
            'own-names.txt' = 'DE67F5F0CC45F80FCBF4ABECE61E403EA5A41D0DB005371CB55F850BCF8E46E2'
            'own-packs.bin' = '15F7B253EED4132DAFA6B941340F34D87F7B88919F01DB127DCD886EA4E36246'
            'own-packs.txt' = '4EA86D017C7BC1126BE2DAF15F59B1044C49416453963191D0CC079003FC60A6'
            'own-picture.bin' = '0F4E212EE4570C83957D367FB81CD6F814BF62B9411EEE0C38005F3E2F4479FF'
            'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
            'own.bin' = '3D19BF848F1BE330318D347ABFBC3E5F002FA70ADA51ED30EF275FFCA6713A2A'
        }
    }
)

function Install-SqCrxLocal([string]$LauncherHome, [string]$Root = (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA')) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'; $list = Join-Path $live 'own-cars.txt'
    foreach ($p in $script:sqCrxLocal) {
        $source = Join-Path $Root $p.Folder; $backup = Join-Path $LauncherHome $p.Backup
        if (-not (Test-Path -LiteralPath "$source\own.bin") -or -not (Test-Path -LiteralPath $list) -or (Test-Path -LiteralPath $backup)) { continue }
        if ((Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -ne $p.From) { continue }
        if ($p.FromFiles) {
            $matchesFrom = $true
            foreach ($file in $p.FromFiles.Keys) {
                $oldFile = Join-Path $live $file
                if (!(Test-Path -LiteralPath $oldFile) -or (Get-FileHash -LiteralPath $oldFile -Algorithm SHA256).Hash -ne $p.FromFiles[$file]) { $matchesFrom = $false; break }
            }
            if (!$matchesFrom) { continue }
        }
        if (Get-Process squeegta, larp, game_scarlett_master -ErrorAction SilentlyContinue) { return }
        $temp = Join-Path $LauncherHome ('crx-' + [guid]::NewGuid())
        [void][IO.Directory]::CreateDirectory($temp)
        try {
            foreach ($file in $p.Files.Keys) {
                [IO.File]::Copy((Join-Path $source $file), (Join-Path $temp $file))
                if ((Get-FileHash -LiteralPath (Join-Path $temp $file) -Algorithm SHA256).Hash -ne $p.Files[$file]) { throw "CR-X $($p.Name): $file in $source is not the file this launcher knows. Nothing was changed." }
            }
            if ($p.FromFiles) {
                if ((Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash -ne $p.From) { continue }
                $matchesFrom = $true
                foreach ($file in $p.FromFiles.Keys) {
                    $oldFile = Join-Path $live $file
                    if (!(Test-Path -LiteralPath $oldFile) -or (Get-FileHash -LiteralPath $oldFile -Algorithm SHA256).Hash -ne $p.FromFiles[$file]) { $matchesFrom = $false; break }
                }
                if (!$matchesFrom) { continue }
            }
            [IO.Directory]::Move($live, $backup)
            try { [IO.Directory]::Move($temp, $live) } catch { [IO.Directory]::Move($backup, $live); throw }
        } finally { if ([IO.Directory]::Exists($temp)) { [IO.Directory]::Delete($temp, $true) } }
    }
}

# At Play: the same, and own.bin's hash for the session's check (Confirm-SqCrxSession).
function Update-SqCrxLocalSession([string]$Stage, [string]$Expected) {
    $home_ = Split-Path -Parent $Stage
    Install-SqCrxLocal $home_
    $list = Join-Path $home_ 'own-cars\own-cars.txt'
    if (-not (Test-Path -LiteralPath $list)) { return $Expected }
    $has = (Get-FileHash -LiteralPath $list -Algorithm SHA256).Hash
    foreach ($p in $script:sqCrxLocal) { if ($p.Files['own-cars.txt'] -eq $has) { return $p.Files['own.bin'] } }
    return $Expected
}
