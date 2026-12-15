import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'watch_player_api.dart';

/// Player Android: WebView con la pagina locale che ospita
/// l'IFrame API di YouTube, come prima della versione web.
WatchPlayerController createWatchPlayerController({
  required WatchPlayerMessageHandler onMessage,
}) {
  return _IoWatchPlayerController(onMessage);
}

class _IoWatchPlayerController implements WatchPlayerController {
  _IoWatchPlayerController(this._onMessage) {
    _webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel(
        'PlayerBridge',
        onMessageReceived: _onBridgeMessage,
      )
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          final url = Uri.tryParse(request.url);
          if (url != null &&
              isAllowedPlayerNavigation(url,
                  isMainFrame: request.isMainFrame)) {
            return NavigationDecision.navigate;
          }
          // Niente uscite dal player: titolo, logo o link YouTube
          // non devono portare fuori dall'app.
          return NavigationDecision.prevent;
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame ?? false) {
            _onMessage({'type': 'error'});
          }
        },
      ))
      ..loadHtmlString(_playerHtml,
          baseUrl: 'https://peppemvolpe-oss.github.io');
    // Il Play toccato nei controlli Flutter non è un gesto
    // utente dentro la WebView: senza questo, Android/YouTube
    // bloccano la riproduzione con audio e il video non parte.
    final platform = _webController.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
    }
  }

  final WatchPlayerMessageHandler _onMessage;
  late final WebViewController _webController;

  void _onBridgeMessage(JavaScriptMessage message) {
    try {
      final data = jsonDecode(message.message) as Map<String, dynamic>;
      _onMessage(data);
    } catch (_) {}
  }

  @override
  void loadVideo(String videoId, double startSec, bool autoplay) {
    _webController.runJavaScript(
        "loadVideo('$videoId', ${startSec.toStringAsFixed(1)}, $autoplay)");
  }

  @override
  void playAt(double startSec) {
    _webController.runJavaScript('playAt(${startSec.toStringAsFixed(1)})');
  }

  @override
  void pauseAt(double startSec) {
    _webController.runJavaScript('pauseAt(${startSec.toStringAsFixed(1)})');
  }

  @override
  void justPlay() => _webController.runJavaScript('justPlay()');

  @override
  void justPause() => _webController.runJavaScript('justPause()');

  @override
  void seekTo(double seconds) {
    _webController.runJavaScript('seekTo(${seconds.toStringAsFixed(1)})');
  }

  @override
  Future<Object?> snapshotRaw() {
    return _webController.runJavaScriptReturningResult('snapshot()');
  }

  @override
  Widget buildView() => WebViewWidget(controller: _webController);

  @override
  void dispose() {}

  static const String _playerHtml = '''
<!DOCTYPE html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>html,body{margin:0;padding:0;background:#000;height:100%}
#player{width:100%;height:100%}</style></head><body>
<div id="player"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
var player=null, ready=false, pending=[];
function send(o){ if(window.PlayerBridge) PlayerBridge.postMessage(JSON.stringify(o)); }
function whenReady(fn){ if(ready) fn(); else pending.push(fn); }
function onYouTubeIframeAPIReady(){
  player=new YT.Player('player',{
    width:'100%',height:'100%',
    playerVars:{controls:0,rel:0,playsinline:1,fs:1,
      origin:'https://peppemvolpe-oss.github.io'},
    events:{
      onReady:function(){ ready=true; send({type:'ready'});
        var queued=pending; pending=[];
        queued.forEach(function(fn){ fn(); });
        setInterval(tick,500); },
      onStateChange:function(e){
        send({type:'state',state:e.data,
          position:player.getCurrentTime?player.getCurrentTime():0,
          duration:player.getDuration?player.getDuration()||0:0});
      },
      onError:function(e){ send({type:'error',code:e.data}); }
    }});
}
function loadVideo(id,start,autoplay){
  whenReady(function(){
    if(autoplay){ player.loadVideoById({videoId:id,startSeconds:start}); }
    else { player.cueVideoById({videoId:id,startSeconds:start}); }
  });
}
function playAt(start){ whenReady(function(){ player.seekTo(start,true); player.playVideo(); }); }
function pauseAt(start){ whenReady(function(){ player.seekTo(start,true); player.pauseVideo(); }); }
function justPlay(){ whenReady(function(){ player.playVideo(); }); }
function justPause(){ whenReady(function(){ player.pauseVideo(); }); }
function seekTo(s){ whenReady(function(){ player.seekTo(s,true); }); }
function snapshotData(){
  if(!ready||!player.getCurrentTime) return {position:0,duration:0,state:-1};
  return {position:player.getCurrentTime()||0,
    duration:player.getDuration?player.getDuration()||0:0,
    state:player.getPlayerState?player.getPlayerState():-1};
}
function snapshot(){ return JSON.stringify(snapshotData()); }
function tick(){ var d=snapshotData(); d.type='tick'; send(d); }
</script></body></html>''';
}
