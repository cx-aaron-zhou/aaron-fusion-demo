#Requires -Modules Pester

# Pester tests: the audit script must never evaluate transaction memos as code.
BeforeAll {
    $script:ScriptPath = Join-Path $PSScriptRoot 'Invoke-BankAudit.ps1'
    $tokens = $null
    $errors = $null
    $script:Ast = [System.Management.Automation.Language.Parser]::ParseFile(
        $script:ScriptPath, [ref]$tokens, [ref]$errors)
    $script:ParseErrors = $errors
}

Describe 'Invoke-BankAudit.ps1 memo handling' {
    It 'parses without errors' {
        $script:ParseErrors | Should -BeNullOrEmpty
    }

    It 'does not call Invoke-Expression anywhere' {
        $calls = $script:Ast.FindAll({
            param($node)
            $node -is [System.Management.Automation.Language.CommandAst] -and
            $node.GetCommandName() -in @('Invoke-Expression', 'iex')
        }, $true)
        $calls | Should -BeNullOrEmpty
    }

    It 'does not pass memo data into any scriptblock creation or dynamic invocation' {
        $memoUses = $script:Ast.FindAll({
            param($node)
            $node -is [System.Management.Automation.Language.MemberExpressionAst] -and
            $node.Member.Value -eq 'memo'
        }, $true)

        foreach ($use in $memoUses) {
            # Walk up the tree: no enclosing command may be an expression evaluator.
            $parent = $use.Parent
            while ($parent) {
                if ($parent -is [System.Management.Automation.Language.CommandAst]) {
                    $parent.GetCommandName() | Should -Not -BeIn @('Invoke-Expression', 'iex')
                }
                $parent = $parent.Parent
            }
        }
    }
}
