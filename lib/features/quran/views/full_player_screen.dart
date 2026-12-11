import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:quran/quran.dart' as quran;

import '../../../core/constants/app_colors.dart';
import '../../../core/helpers/hive_helper.dart';
import '../../../core/services/sleep_timer_service.dart';
import '../../../main.dart' show audioPlayer;
import '../../../shared/widgets/sleep_timer_dialog.dart';
import '../logic/player_bloc/player_bloc_bloc.dart';

/// شاشة التشغيل الكاملة: بتفتح من الشريط المصغر في الهوم.
///
/// مش بتعمل أي حاجة للصوت بنفسها — نفس [audioPlayer] العام اللي الشريط المصغر
/// بيستخدمه، فالصوت ما بيقطعش وهي بتفتح أو بتتقفل، والشريط بيفضل مكانه.
/// الشكل نفسه، من غير أي مصدر بيانات: بياخد الحالة جاهزة ويرسمها.
///
/// الفصل ده مقصود: الشاشة الحقيقية بتربطه بالصوت، والاختبار/اللقطة بيدّوه
/// بيانات ثابتة، فبنشوف نفس التصميم بالظبط من غير ما نشغّل مشغل حقيقي.
class PlayerView extends StatelessWidget {
  const PlayerView({
    super.key,
    required this.title,
    required this.subtitle,
    this.photoUrl,
    this.position = Duration.zero,
    this.total = Duration.zero,
    this.buffered = Duration.zero,
    this.playing = false,
    this.busy = false,
    this.canPrevious = false,
    this.canNext = false,
    this.onPlayPause,
    this.onSeek,
    this.onPrevious,
    this.onNext,
    this.onSkip,
    this.footer,
  });

  final String title;
  final String subtitle;
  final String? photoUrl;
  final Duration position;
  final Duration total;
  final Duration buffered;
  final bool playing;
  final bool busy;
  final bool canPrevious;
  final bool canNext;
  final VoidCallback? onPlayPause;
  final ValueChanged<Duration>? onSeek;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<Duration>? onSkip;
  final Widget? footer;

  static const Color deep = Color(0xFF0E3A2C);
  static const Color soft = Color(0xFF1A5F4A);
  static const Color gold = Color(0xFFD9B65E);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: deep,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[soft, deep, Color(0xFF07201A)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _topBar(context),
              const Spacer(),
              _cover(),
              const Spacer(),
              _titles(),
              const SizedBox(height: 18),
              _progress(),
              const SizedBox(height: 8),
              _controls(),
              const SizedBox(height: 22),
              if (footer != null) footer!,
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.keyboard_arrow_down_rounded,
                color: Colors.white, size: 30),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 46),
        ],
      ),
    );
  }

  Widget _cover() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double size = (c.maxHeight * 0.72).clamp(140.0, 300.0);
        return Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: gold.withOpacity(0.55), width: 2),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withOpacity(0.45),
                  blurRadius: 30,
                  offset: const Offset(0, 18),
                ),
              ],
              image: photoUrl != null
                  ? DecorationImage(
                      image: CachedNetworkImageProvider(photoUrl!),
                      fit: BoxFit.cover,
                    )
                  : null,
              color: const Color(0xFF123A2C),
            ),
            child: photoUrl == null
                ? Icon(Icons.person_rounded,
                    size: size * 0.35, color: Colors.white24)
                : null,
          ),
        );
      },
    );
  }

  Widget _titles() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: <Widget>[
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Cairo',
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Cairo',
              color: Colors.white70,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _progress() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: ProgressBar(
        progress: position,
        total: total,
        buffered: buffered,
        onSeek: onSeek,
        barHeight: 4,
        baseBarColor: Colors.white24,
        bufferedBarColor: Colors.white12,
        progressBarColor: gold,
        thumbColor: gold,
        thumbRadius: 7,
        timeLabelTextStyle: const TextStyle(
          fontFamily: 'Cairo',
          color: Colors.white60,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _controls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        _side(Icons.replay_10_rounded,
            onSkip == null ? null : () => onSkip!(const Duration(seconds: -10))),
        const SizedBox(width: 8),
        _side(Icons.skip_previous_rounded, canPrevious ? onPrevious : null),
        const SizedBox(width: 14),
        GestureDetector(
          onTap: onPlayPause,
          child: Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(color: gold, shape: BoxShape.circle),
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(22),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: deep,
                    ),
                  )
                : Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: deep,
                    size: 40,
                  ),
          ),
        ),
        const SizedBox(width: 14),
        _side(Icons.skip_next_rounded, canNext ? onNext : null),
        const SizedBox(width: 8),
        _side(Icons.forward_10_rounded,
            onSkip == null ? null : () => onSkip!(const Duration(seconds: 10))),
      ],
    );
  }

  Widget _side(IconData icon, VoidCallback? onTap) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, size: 30, color: onTap == null ? Colors.white24 : Colors.white),
    );
  }
}

/// الشاشة الحقيقية: بتربط [PlayerView] بنفس المشغل العام اللي الشريط المصغر
/// بيستخدمه، فالصوت ما بيقطعش وهي بتفتح أو بتتقفل.
class FullPlayerScreen extends StatelessWidget {
  const FullPlayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PlayerBlocBloc, PlayerBlocState>(
      builder: (BuildContext context, PlayerBlocState state) {
        if (state is! PlayerBlocPlaying) {
          return const PlayerView(title: 'المشغل', subtitle: 'مفيش حاجة شغالة دلوقتي');
        }
        return StreamBuilder<SequenceState?>(
          stream: audioPlayer.sequenceStateStream,
          builder: (BuildContext context, AsyncSnapshot<SequenceState?> snap) {
            final SequenceState? seq = snap.data;
            final MediaItem? item = seq?.currentSource?.tag;
            final String surah =
                item?.title ?? quran.getSurahNameArabic(state.suraNumber);
            final String reciter = item?.artist ?? state.reciter.name;
            final String? photo = getValue('${state.reciter.name} photo url');
            return StreamBuilder<Duration>(
              stream: audioPlayer.positionStream,
              builder: (BuildContext context, AsyncSnapshot<Duration> pos) {
                return StreamBuilder<PlayerState>(
                  stream: audioPlayer.playerStateStream,
                  builder: (BuildContext context, AsyncSnapshot<PlayerState> ps) {
                    final PlayerState? s = ps.data;
                    final bool playing = s?.playing ?? false;
                    final bool busy = s?.processingState == ProcessingState.loading ||
                        s?.processingState == ProcessingState.buffering;
                    return PlayerView(
                      title: surah,
                      subtitle: reciter,
                      photoUrl: photo,
                      position: pos.data ?? Duration.zero,
                      total: audioPlayer.duration ?? Duration.zero,
                      buffered: audioPlayer.bufferedPosition,
                      playing: playing,
                      busy: busy,
                      canPrevious: audioPlayer.hasPrevious,
                      canNext: audioPlayer.hasNext,
                      onPlayPause: () => playing ? audioPlayer.pause() : audioPlayer.play(),
                      onSeek: (Duration d) => audioPlayer.seek(d),
                      onPrevious: () => audioPlayer.seekToPrevious(),
                      onNext: () => audioPlayer.seekToNext(),
                      onSkip: _skip,
                      footer: _footer(context),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  void _skip(Duration by) {
    final Duration total = audioPlayer.duration ?? Duration.zero;
    Duration next = audioPlayer.position + by;
    if (next < Duration.zero) next = Duration.zero;
    if (total > Duration.zero && next > total) next = total;
    audioPlayer.seek(next);
  }

  Widget _footer(BuildContext context) {
    final SleepTimerService timer = Get.find<SleepTimerService>();
    return Obx(
      () => TextButton.icon(
        onPressed: () => SleepTimerDialog.show(context),
        icon: Icon(
          timer.isActive ? Icons.timer_rounded : Icons.timer_outlined,
          size: 18,
          color: timer.isActive ? PlayerView.gold : Colors.white60,
        ),
        label: Text(
          timer.isActive ? 'مؤقت النوم شغال' : 'مؤقت النوم',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 13,
            color: timer.isActive ? PlayerView.gold : Colors.white60,
          ),
        ),
      ),
    );
  }
}
