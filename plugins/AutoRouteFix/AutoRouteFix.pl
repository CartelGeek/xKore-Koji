package AutoRouteFix;
use strict;
use warnings;
use Plugins;
use Log qw(message warning);
use Commands;

Plugins::register('AutoRouteFix', 'Reinicia AI quando detecta rota travada', \&unload);

my $cooldown   = 10;
my $last_reset = 0;

my $hook_id = Log::addHook(\&on_log);
Log::message "[AutoRouteFix] Plugin carregado. Escutando logs de console.\n";

sub on_log {
    my ($type, $domain, $level, $verbosity, $msg, $user_data, $near, $far) = @_;
    
    return if $level > $verbosity;
    
    if ($msg =~ /(Travado durante rota\.?|Stuck at|step size to|timeout)/i) {
        my $now = time();
        
        return if ($now - $last_reset) < $cooldown;
        Log::warning "[AutoRouteFix] Travamento detectado. Reiniciando AI...\n";
        Commands::run("ai manual");
        Commands::run("ai clear");
        Commands::run("ai on");
        $last_reset = $now;
    }
}

sub unload {
    Log::delHook($hook_id);
    Log::message "[AutoRouteFix] Plugin descarregado. Hook removido.\n";
}

1;
