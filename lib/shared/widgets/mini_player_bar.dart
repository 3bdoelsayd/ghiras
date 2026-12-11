import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/constants/app_colors.dart';
import '../../features/quran/logic/player_bloc/player_bloc_bloc.dart';
import '../../features/quran/logic/player_bar_bloc/player_bar_bloc.dart';
import '../../core/helpers/hive_helper.dart';
import '../../core/utils/app_router.dart';
import '../../core/services/sleep_timer_service.dart';
import 'sleep_timer_dialog.dart';
import 'package:ghiras/main.dart';
import 'package:get/get.dart';

class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    final isTablet = MediaQuery.of(context).size.width > 600;

    return BlocBuilder<PlayerBarBloc, PlayerBarState>(
      builder: (context, barState) {
        if (barState is PlayerBarHidden || barState is PlayerBarClosed) {
          return const SizedBox.shrink();
        }

        return BlocBuilder<PlayerBlocBloc, PlayerBlocState>(
          builder: (context, playerState) {
            if (playerState is! PlayerBlocPlaying) {
              return const SizedBox.shrink();
            }

            return StreamBuilder<SequenceState?>(
              stream: audioPlayer.sequenceStateStream,
              builder: (context, snapshot) {
                final sequenceState = snapshot.data;
                if (sequenceState == null) return const SizedBox.shrink();

                final currentItem = sequenceState.currentSource?.tag;
                final title = currentItem?.title ?? "القرآن الكريم";
                final artist = currentItem?.artist ?? playerState.reciter.name;
                final photoUrl = getValue("${playerState.reciter.name} photo url");
                final thumbSize = isTablet ? 36.0 : 40.w;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // شريط التقدم في الأعلى
                    _buildProgressBar(),
                    
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => context.push(AppRouter.player),
                      child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isTablet ? 12 : 10.w,
                        isTablet ? 6 : 4.h,
                        isTablet ? 6 : 4.w,
                        isTablet ? 6 : 4.h,
                      ),
                      child: Row(
                        children: [
                          // صورة القارئ
                          Container(
                            width: thumbSize,
                            height: thumbSize,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10.r),
                              image: photoUrl != null 
                                ? DecorationImage(
                                    image: CachedNetworkImageProvider(photoUrl),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                            ),
                            child: photoUrl == null 
                              ? Icon(Icons.person_rounded, color: AppColors.primary, size: isTablet ? 20.0 : 20.sp)
                              : null,
                          ),
                          SizedBox(width: isTablet ? 12 : 10.w),
                          
                          // المعلومات
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    color: AppColors.textDark,
                                    fontSize: isTablet ? 13.0 : 12.sp,
                                    fontWeight: FontWeight.w900,
                                    fontFamily: 'Cairo',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  artist,
                                  style: TextStyle(
                                    color: AppColors.textGrey,
                                    fontSize: isTablet ? 11.0 : 10.sp,
                                    fontFamily: 'Cairo',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),

                          // أزرار التحكم
                          _buildActionButtons(context, isTablet),
                        ],
                      ),
                    ),
                    ),
                    Divider(height: 1, color: AppColors.divider),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildProgressBar() {
    return StreamBuilder<Duration>(
      stream: audioPlayer.positionStream,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        final duration = audioPlayer.duration ?? Duration.zero;

        return ProgressBar(
          progress: position,
          total: duration,
          buffered: audioPlayer.bufferedPosition,
          onSeek: (duration) => audioPlayer.seek(duration),
          barHeight: 2.h,
          baseBarColor: Colors.transparent,
          progressBarColor: AppColors.primary,
          bufferedBarColor: Colors.transparent,
          thumbColor: AppColors.primary,
          thumbRadius: 0,
          timeLabelLocation: TimeLabelLocation.none,
        );
      },
    );
  }

  Widget _buildActionButtons(BuildContext context, bool isTablet) {
    final timerService = Get.find<SleepTimerService>();
    final btnSize = isTablet ? 20.0 : 22.0;

    return StreamBuilder<PlayerState>(
      stream: audioPlayer.playerStateStream,
      builder: (context, snapshot) {
        final playerState = snapshot.data;
        final playing = playerState?.playing;
        final processingState = playerState?.processingState;

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Obx(() => IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: Icon(
                timerService.isActive ? Icons.timer_rounded : Icons.timer_outlined,
                color: timerService.isActive ? AppColors.primary : AppColors.textMuted,
                size: isTablet ? 18.0 : 18.sp,
              ),
              onPressed: () => SleepTimerDialog.show(context),
            )),
            SizedBox(width: isTablet ? 8 : 8.w),
            _playerBtn(
              icon: Icons.skip_previous_rounded, 
              onTap: audioPlayer.hasPrevious ? () => audioPlayer.seekToPrevious() : null,
              size: btnSize,
            ),
            
            GestureDetector(
              onTap: () {
                if (playing == true) {
                  audioPlayer.pause();
                } else {
                  audioPlayer.play();
                }
              },
              child: Container(
                width: isTablet ? 34.0 : 32.w,
                height: isTablet ? 34.0 : 32.h,
                margin: EdgeInsets.symmetric(horizontal: isTablet ? 4 : 4.w),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: processingState == ProcessingState.loading ||
                        processingState == ProcessingState.buffering
                    ? Padding(
                        padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                      )
                    : Icon(
                        playing == true ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: AppColors.primary,
                        size: isTablet ? 22.0 : 22.sp,
                      ),
              ),
            ),

            _playerBtn(
              icon: Icons.skip_next_rounded,
              onTap: audioPlayer.hasNext ? () => audioPlayer.seekToNext() : null,
              size: btnSize,
            ),
            
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: Icon(Icons.close_rounded, color: AppColors.textMuted, size: isTablet ? 16.0 : 16.sp),
              onPressed: () => context.read<PlayerBlocBloc>().add(ClosePlayerEvent()),
            ),
          ],
        );
      },
    );
  }

  Widget _playerBtn({required IconData icon, required VoidCallback? onTap, double size = 22}) {
    return IconButton(
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
      icon: Icon(icon, color: onTap == null ? AppColors.textMuted : AppColors.primary, size: size),
      onPressed: onTap,
    );
  }
}
