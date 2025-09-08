package webMonitorPlugin;
# ------------------------------
# How use:
#
# Install the following packages:
#
#      Protocol::WebSocket
#      JSON::Any
#      JSON::PP
#      Wx
#      File::ReadBackwards
#
# Add in your config.txt
#
# webBind localhost
# webPort XXXX
# webMapURL http://www.ragdata.com/images/maps/%s.jpg
#
# Where XXXX is a number of your choice. Ex:
# webPort 1020
#
# If webPort not defined in config, the default port is 1025
# ------------------------------
# Set only one port for each bot. For more details, visit:
# [OpenKoreBR]
#	http://openkore.com.br/index.php?/topic/3189-webmonitor-v2-by-bonscott/
# [OpenKore International]
#	http://forums.openkore.com/viewtopic.php?f=34&t=18264
#############################################

use strict;
use FindBin;
use Plugins;
use Settings;
use warnings;
use Log qw(message warning error);
use Utils;
use Settings;
use Translation;
use Time::HiRes qw(time);
use File::Spec;

our $path;
BEGIN {
	$path = $Plugins::current_plugin_folder;
}
use lib $path;
use webMonitorServer;
use Globals;

# Initialize some variables as well as plugin hooks

my $port;
my $bind;
my $webserver;
our $socketServer;

Plugins::register('webMonitor', 'Web interface monitor Custom by Vampireblood7079 xRAYS-CHEAT', \&Unload);

sub center {
	my ($text, $width, $padchar) = @_;
	$padchar //= ' ';
	my $padding = int(($width - length($text)) / 2);
	return $padchar x $padding . $text . $padchar x ($width - $padding - length($text));
}

my $expHook;
my $disconnectHook;

our (
    $bExpSwitch, $jExpSwitch, $totalBaseExp, $totalJobExp,
    $startTime_EXP, $startingzeny, $dmgpsec, $totaldmg, $elasped,
    $totalelasped, %itemChange, @monsters_Killed, $bytesSent,
    $dc_count
);

$disconnectHook = Plugins::addHook('disconnected', \&onDisconnected);
$expHook = Commands::register(
    ['exp2', 'exp2 [report|monster|item|output|reset|dc] - Show EXP and loot report', \&cmdExp]
);

my $hook = Plugins::addHooks(
	['mainLoop_post', \&mainLoop],
	['start3', \&post_loading],
);

sub Unload {
	Plugins::delHooks($hook);
	    Plugins::delHook($disconnectHook);
    Commands::unregister($expHook);
}

##### Seting webServer after of plugins loads
sub post_loading {
	$port = $config{webPort} || 1025;
	$bind = $config{webBind} || "localhost";

	eval {
		$webserver = new webMonitorServer($port, $bind);
	};
	unless ($webserver) {
		error "webMonitor failed to start: $@\n";
		Unload;
	}

	eval {
		require WebMonitor::WebSocketServer;
		$socketServer = new WebMonitor::WebSocketServer(undef, $bind);
	};
	unless ($socketServer) {
		error "WebSocket server failed to start: $@\n"
	}
}

sub mainLoop {
	return if !$webserver;
	$webserver->iterate;
	$socketServer->iterate if $socketServer;
}

# === BEGIN EXP REPORT LOGIC MERGED ===
# exp_report v.1.0.0
# edit by Vampireblood7079 xRAYS-CHEAT

sub onDisconnected {
    $dc_count++;
    warning "[DisconnectCount] Disconnected! Total DCs: $dc_count\n";
}

sub cmdExp {
	my (undef, $args) = @_;
	$dc_count //= 0;
    $args //= '';
    my ($arg1) = $args =~ /^(\w+)/;
    $arg1 //= '';

	my $knownArg;
	my $msg;

	if ($arg1 eq "reset") {
		$knownArg = 1;
		($bExpSwitch,$jExpSwitch,$totalBaseExp,$totalJobExp) = (2,2,0,0);
		$startTime_EXP = time;
		$startingzeny = $char->{zeny} if $char;
		undef @monsters_Killed;
		$dmgpsec = $totaldmg = $elasped = $totalelasped = 0;
		%itemChange = ();
		$char->{'deathCount'} = 0;
		$bytesSent = 0;
		$packetParser->{bytesProcessed} = 0 if $packetParser;
		$dc_count = 0;
		message T("Exp counter reset.\n"), "success";
		return;
	}

	if ($arg1 eq "dc") {
		$knownArg = 1;
		message TF("Disconnected count this session: %s\n", $dc_count), "info";
		return;
	}

	if (!$char) {
		error T("Exp report not yet ready\n");
		return;
	}

	my $fh;
	if ($arg1 eq "output") {
		my $log_file = File::Spec->catfile($Settings::logs_folder, "exp.txt");
		open($fh, '>>:utf8', $log_file) or do {
			error "Cannot open log file.\n";
			return;
		};
	}

	if ($arg1 eq "" || $arg1 eq "report" || $arg1 eq "output") {
		$knownArg = 1;
		my ($endTime_EXP, $w_sec, $bExpPerHour, $jExpPerHour, $EstB_sec, $percentB, $percentJ, $zenyMade, $zenyPerHour, $EstJ_sec, $percentJhr, $percentBhr);
		$endTime_EXP = time;
		$w_sec = int($endTime_EXP - $startTime_EXP);
		if ($w_sec > 0) {
			$zenyMade = $char->{zeny} - $startingzeny;
			$bExpPerHour = int($totalBaseExp / $w_sec * 3600);
			$jExpPerHour = int($totalJobExp / $w_sec * 3600);
			$zenyPerHour = int($zenyMade / $w_sec * 3600);
			if ($char->{exp_max} && $bExpPerHour){
				$percentB = "(".sprintf("%.2f",$totalBaseExp * 100 / $char->{exp_max})."%)";
				$percentBhr = "(".sprintf("%.2f",$bExpPerHour * 100 / $char->{exp_max})."%)";
				$EstB_sec = int(($char->{exp_max} - $char->{exp})/($bExpPerHour/3600));
			}
			if ($char->{exp_job_max} && $jExpPerHour){
				$percentJ = "(".sprintf("%.2f",$totalJobExp * 100 / $char->{exp_job_max})."%)";
				$percentJhr = "(".sprintf("%.2f",$jExpPerHour * 100 / $char->{exp_job_max})."%)";
				$EstJ_sec = int(($char->{'exp_job_max'} - $char->{exp_job})/($jExpPerHour/3600));
			}
		}

		# undef
		$percentB //= "";
		$percentJ //= "";
		$percentBhr //= "";
		$percentJhr //= "";
		$EstB_sec //= 0;
		$EstJ_sec //= 0;
		$char->{deathCount} //= 0;

		$msg .= center(T(" Exp Report "), 50, '-') ."\n".
			TF( "Botting time : %s\n" .
				"BaseExp      : %s %s\n" .
				"JobExp       : %s %s\n" .
				"BaseExp/Hour : %s %s\n" .
				"JobExp/Hour  : %s %s\n" .
				"zeny         : %s\n" .
				"zeny/Hour    : %s\n" .
				"Base Levelup Time Estimation : %s\n" .
				"Job Levelup Time Estimation  : %s\n" .
				"Died         : %s\n" .
				"Disconnected : %s\n" .
				"Bytes Sent   : %s\n" .
				"Bytes Rcvd   : %s\n",
				timeConvert($w_sec), formatNumber($totalBaseExp), $percentB,
				formatNumber($totalJobExp), $percentJ,
				formatNumber($bExpPerHour), $percentBhr,
				formatNumber($jExpPerHour), $percentJhr,
				formatNumber($zenyMade), formatNumber($zenyPerHour),
				timeConvert($EstB_sec), timeConvert($EstJ_sec),
				$char->{'deathCount'}, $dc_count,
				formatNumber($bytesSent), $packetParser && formatNumber($packetParser->{bytesProcessed})
			);
		
		$interface->{report}->{disconnectCount} = $dc_count // 0;
		
		if ($arg1 eq "") {
			$msg .= ('-'x50) . "\n";
			message $msg, "list";
		}
		print $fh $msg if $fh;
	}

	if ($arg1 eq "monster" || $arg1 eq "report" || $arg1 eq "output") {
		$knownArg = 1;
		my $total;
		$msg .= center(T(" Monster Killed Count "), 40, '-') ."\n".
			T("#   ID     Name                    Count\n");
		for (my $i = 0; $i < @monsters_Killed; $i++) {
			next if ($monsters_Killed[$i] eq "");
			$msg .= swrite(
				"@<< @<<<<< @<<<<<<<<<<<<<<<<<<<<<< @<<<<< ",
				[$i, $monsters_Killed[$i]{nameID}, $monsters_Killed[$i]{name}, $monsters_Killed[$i]{count}]
			);
			$total += $monsters_Killed[$i]{count};
		}
		$msg .= "\n" . TF("Total number of killed monsters: %s\n", $total) . ('-'x40) . "\n";
		message $msg, "list" if ($arg1 eq "monster" || $arg1 eq "");
		print $fh $msg if $fh;
	}

	if ($arg1 eq "item" || $arg1 eq "report" || $arg1 eq "output") {
		$knownArg = 1;
		$msg .= center(T(" Item Change Count "), 36, '-') ."\n".
			T("Name                           Count\n");
		for my $item (sort keys %itemChange) {
			next unless $itemChange{$item};
			$msg .= swrite(
				"@<<<<<<<<<<<<<<<<<<<<<<<<<<<<< @<<<<<<",
				[$item, $itemChange{$item}]
			);
		}
		$msg .= ('-'x36) . "\n";
		message $msg, "list";
		print $fh $msg if $fh;
	}

	close($fh) if $fh;

	if (!$knownArg) {
		error T("Syntax error in function 'exp2' (Exp Report)\n" .
			"Usage: exp2 [<report | monster | item | reset | output | dc>]\n");
	}
}

1;
# === END EXP REPORT LOGIC MERGED ===
