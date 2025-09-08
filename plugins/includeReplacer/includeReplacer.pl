# includeReplacer v0 plugin by Paranoid

package includeReplacer;

use utf8;
use Log qw(message error debug);
use Globals qw(%config);

Plugins::register("includeReplacer", "Replace !include in the configuration file", \&unload);

my $cmd = Commands::register(
	['irepl','irepl',\&replace],
);

sub unload {
	Commands::unregister($cmd);
	message("[plugin:includeReplacer] Plugin reloading or unloading\n", "success");
    undef $cmd;
}

sub replace {
    my ($cmd, $args) = @_;

    my $includeFile = validateIncludeFile($args);

    if ($includeFile) {
        changeInclude($includeFile);
        Commands::run("reload config");
    } else {
        error "[plugin:includeReplacer] The file does not exist in the configuration folder\n";
    }
}

sub validateIncludeFile {
        my ($arg) = @_;
        return unless defined $arg && $arg ne '';

        # Adiciona .txt se não tiver
        $arg .= '.txt' unless $arg =~ /\.txt$/i;

        # Pega a(s) pasta(s) de configuração
        my @folders = Settings::getControlFolders ? Settings::getControlFolders() : ('.');
        foreach my $folder (@folders) {
            my $filepath = "$folder/$arg";
            if (-f $filepath) {
                return $arg;
            }
        }
        return; # Não encontrado
    }

sub changeInclude {
    my ($arg) = @_;

    my $includeFile = $arg;

    # Lê o arquivo de configuração
    my $config_file = $Settings::configFiles[0] || $Settings::config_file || "config.txt";
    unless (-f $config_file) {
        error "[plugin:includeReplacer] Config file not found: $config_file\n";
        return;
    }

    open my $fh, '<', $config_file or do {
        error "[plugin:includeReplacer] Could not open $config_file: $!\n";
        return;
    };

    my @lines;
    my $changed = 0;
    while (my $line = <$fh>) {
        if ($line =~ /^\s*!include\s+(.+)$/) {
            # Substitui a linha !include pelo novo arquivo
            $line = "!include $includeFile\n";
            $changed = 1;
        }
        push @lines, $line;
    }
    close $fh;

    # Se não havia !include, adiciona no final
    unless ($changed) {
        push @lines, "!include $includeFile\n";
        $changed = 1;
    }

    # Escreve de volta no arquivo de configuração
    open my $out, '>', $config_file or do {
        error "[plugin:includeReplacer] Could not write to $config_file: $!\n";
        return;
    };
    print $out @lines;
    close $out;

    message "[plugin:includeReplacer] Include file changed to: $includeFile\n", "success";
}


1;