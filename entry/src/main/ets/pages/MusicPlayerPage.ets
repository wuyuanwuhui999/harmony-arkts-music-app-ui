import * as colors from '../theme/color';
import * as size from '../theme/size';
import { MusicStorageInterface,LoopMode,SwitchEnum, MusicInterface, MusicOrderInterface} from '../interface/Index';
import display from '@ohos.display';
import { HOST,MUSIC_STORAGE } from '../common/constant';
import { LIKE_INNER_EVENT } from '../common/config';
import { SocialEnum } from '../common/enum';
import Lyric,{LineInterface} from '../utils/Lyric';
import media from '@ohos.multimedia.media';
import { formatSecond,useUpdateStorage, useAppStorage} from '../utils/common';
import { deleteMusicLikeService, getMusicDetailService, insertMusicLikeService, insertMusicRecordService, isMusicFavoriteService, updateMusicRecordPlayDurationService, getPendingMusicOrderService, createMusicOrderService, payMusicOrderService } from '../service/Index';
import promptAction from '@ohos.promptAction';
import emitter from '@ohos.events.emitter'
import BottomDialogComponent from '../components/BottomDialogComponent';
import DialogComponent from '../components/DialogComponent';
import CommentComponent from '../components/CommentComponent';
import FavoriteComponent from '../components/FavoriteComponent';
import router from '@ohos.router';

@Entry
@Component
struct MusicPlayerPage {
  @State lyric:Lyric|null = null;
  @State currentLineNum:number = 0;
  @State angle:number = 0;
  @State duration:number = 0;
  @State currentTime:number = 0;
  @State progress:number = 0;
  @State showPopupLoopMode:boolean = false;
  @State isPreview:boolean = false; // 当前歌曲是否为试听版本（试听只有总时长的一半，播完直接下一首）
  @State @Watch("onMusicChange") musicModel:MusicInterface = {} as MusicInterface;
  @State isFavorite:boolean = false;
  @State needVip:number = 0; // 是否需要会员：1=会员专享 0=免费
  @State isVip:boolean = false; // 当前用户是否为有效会员（getMusicDetail 返回）
  @State isPurchased:boolean = false; // 是否已购买该单曲（getMusicDetail 返回，永久有效）
  @State price:number = 0; // 单曲价格（元，getMusicDetail 返回）
  @StorageLink(MUSIC_STORAGE) musicStorage:  MusicStorageInterface = useAppStorage()
  private loopMode:Record<string,Resource> = {
    [LoopMode.ORDER]:$r('app.media.icon_music_order'),
    [LoopMode.REPEAT]:$r('app.media.icon_music_loop'),
    [LoopMode.RANDOM]:$r('app.media.icon_music_random')
  }
  private switchMode:SwitchEnum | null = null
  private loading:boolean = false;
  private commentDialogController: CustomDialogController | null = null;
  private favoriteDialogController: CustomDialogController | null = null;
  private buyDialogController: CustomDialogController | null = null; // 单曲购买/支付弹窗
  private buyDialogTitle:string = ''; // 弹窗标题
  private buyDialogContent:string = ''; // 弹窗正文（歌曲名、价格、订单号）
  private buyDialogConfirmText:string = '确定'; // 确定 / 立即付款
  private orderNo:string = ''; // 待支付/新下单的单曲订单号
  private buyLoading:boolean = false; // 下单/支付中，防重复点击
  private scroller: Scroller = new Scroller()
  private circleSize:number = px2vp(display.getDefaultDisplaySync().width * 0.8)
  private currentDetail:MusicInterface | null = null; // 当前歌曲详情，重复播放同一首歌时复用，不重复请求
  private skipCount:number = 0; // 连续跳过（无时长/无地址）的次数，防止整张列表无效时死循环
  private settingSource:boolean = false; // 正在取详情并设置播放源，避免 idle 回调与主动调用重复执行

  async aboutToAppear() {
    if(this.musicStorage.audio == null){
      this.musicStorage.audio = await media.createAVPlayer();
      // 恢复上次选择的循环模式：单曲循环依赖原生 loop 自动重播，重启 App 后需要重新设置
      this.musicStorage.audio.loop = this.musicStorage.loop === LoopMode.REPEAT;
      this.setAVPlayerCallback();
      this.musicStorage.recordList.push(this.musicStorage.musicItem as MusicInterface)
      useUpdateStorage(this.musicStorage);
      // 列表接口不返回播放地址，先取歌曲详情再设置播放地址与总时长
      await this.useSetPlaySource();
    }else{
      this.setAVPlayerCallback();
      // 播放器已存在（页面重建），不重复设置 url，只恢复总时长与试听标记
      const detail = await this.useMusicDetail();
      if (detail?.duration) {
        this.duration = detail.duration * 1000;
        this.isPreview = this.useIsPreview(detail);
        // 试听版本不能交给原生 loop 重播
        if (this.musicStorage.audio) {
          this.musicStorage.audio.loop = this.musicStorage.loop === LoopMode.REPEAT && !this.isPreview;
        }
      }
    }
    this.musicModel = this.musicStorage.musicItem as MusicInterface;
  }

  /**
   * @description: 获取当前歌曲详情（播放地址、总时长、试听标记）
   * 同一首歌重复播放时复用已取到的详情，不重复调用 getMusicDetail；
   * 新歌曲或缓存中恢复的歌曲都会重新请求（会员可能已到期）
   * @date: 2026-11-19 20:32
   * @author wuwenqiang
   */
  async useMusicDetail():Promise<MusicInterface | null> {
    const musicId = this.musicStorage.musicItem?.id ?? -1;
    if (musicId <= 0) return null;
    if (this.currentDetail?.id === musicId) {
      this.useSetVipState(this.currentDetail); // 复用详情时也刷新会员/已购状态
      return this.currentDetail; // 重复播放
    }
    try {
      const res = await getMusicDetailService(musicId);
      if (res?.data && this.usePlayUrl(res.data)) {
        this.currentDetail = res.data;
        this.useSetVipState(res.data);
        return res.data;
      }
    } catch (e) {
      console.error(`获取歌曲详情失败: ${JSON.stringify(e)}`);
    }
    return null;
  }

  /**
   * @description: 记录当前歌曲的会员/已购状态与单曲价格（vip 图标显示与购买流程用）
   * @date: 2026-12-31 23:20
   * @author wuwenqiang
   */
  useSetVipState(detail:MusicInterface) {
    this.needVip = detail.needVip ?? 0;
    this.isVip = detail.isVip === true;
    this.isPurchased = detail.isPurchased === true;
    this.price = detail.price ?? 0;
  }

  /**
   * @description: vip 图标是否为已激活状态（有效会员 或 已购该单曲，都能播完整版）
   * @date: 2026-12-31 23:22
   * @author wuwenqiang
   */
  useVipActive():boolean {
    return this.isVip || this.isPurchased;
  }

  /**
   * @description: 点击 vip 图标：查有没有待支付订单，有待支付订单直接显示订单信息，没有则显示购买弹窗
   * @date: 2026-12-31 23:25
   * @author wuwenqiang
   */
  useBuyMusic() {
    const musicId = this.musicStorage.musicItem?.id ?? -1;
    if (musicId <= 0) return;
    getPendingMusicOrderService(musicId).then((res) => {
      const order = res.data;
      if (order?.hasPendingOrder) {
        // 有待支付订单：显示订单信息 + 立即付款
        this.orderNo = order.orderNo ?? '';
        this.buyDialogTitle = '待支付订单';
        this.buyDialogContent = this.useBuyContent(order);
        this.buyDialogConfirmText = '立即付款';
      } else {
        // 没有待支付订单：显示购买信息 + 确定（下单）
        this.orderNo = '';
        this.buyDialogTitle = '购买该歌曲';
        this.buyDialogContent = this.useBuyContent(null);
        this.buyDialogConfirmText = '确定';
      }
      this.useOpenBuyDialog();
    });
  }

  /**
   * @description: 购买弹窗正文：歌曲名称 + 价格（有待支付订单时再显示订单号）
   * @date: 2026-12-31 23:28
   * @author wuwenqiang
   */
  useBuyContent(order:MusicOrderInterface | null):string {
    const songName = order?.songName ?? this.musicStorage.musicItem?.songName ?? '';
    const price = order?.price ?? this.price;
    let content = `歌曲：${songName}\n价格：¥${price}`;
    if (order?.orderNo) {
      content += `\n订单号：${order.orderNo}`;
    }
    return content;
  }

  /**
   * @description: 打开单曲购买/支付弹窗
   * @date: 2026-12-31 23:30
   * @author wuwenqiang
   */
  useOpenBuyDialog() {
    this.buyDialogController?.close();
    this.buyDialogController = new CustomDialogController({
      customStyle: false,
      builder: DialogComponent({
        title: this.buyDialogTitle,
        content: this.buyDialogContent,
        confirmText: this.buyDialogConfirmText,
        cancel: () => {
          this.buyDialogController?.close();
        },
        confirm: () => {
          this.useBuyDialogConfirm();
        }
      }),
      alignment: DialogAlignment.Center,
      autoCancel: true
    });
    this.buyDialogController.open();
  }

  /**
   * @description: 弹窗确定按钮：没有订单号先下单（确定→立即付款），有订单号就支付
   * @date: 2026-12-31 23:32
   * @author wuwenqiang
   */
  useBuyDialogConfirm() {
    if (this.buyLoading) return;
    if (this.orderNo) {
      this.usePayMusicOrder();
    } else {
      this.useCreateMusicOrder();
    }
  }

  /**
   * @description: 下单（createMusicOrder），成功后弹窗按钮变「立即付款」并显示订单信息
   * @date: 2026-12-31 23:35
   * @author wuwenqiang
   */
  useCreateMusicOrder() {
    const musicId = this.musicStorage.musicItem?.id ?? -1;
    if (musicId <= 0) return;
    this.buyLoading = true;
    createMusicOrderService(musicId).then((res) => {
      const order = res.data;
      this.orderNo = order?.orderNo ?? '';
      this.buyDialogTitle = '待支付订单';
      this.buyDialogContent = this.useBuyContent(order);
      this.buyDialogConfirmText = '立即付款';
      this.useOpenBuyDialog(); // 重新打开弹窗：确定按钮变立即付款
    }).finally(() => {
      this.buyLoading = false;
    });
  }

  /**
   * @description: 支付单曲订单（mock 支付），成功后 vip 图标变 active 并播放完整歌曲
   * @date: 2026-12-31 23:38
   * @author wuwenqiang
   */
  usePayMusicOrder() {
    if (this.buyLoading) return;
    this.buyLoading = true;
    payMusicOrderService(this.orderNo).then((res) => {
      promptAction.showToast({
        message: res.msg || '支付成功',
        duration: 2000,
        bottom: px2vp(display.getDefaultDisplaySync().height) / 2
      });
      this.buyDialogController?.close();
      this.buyDialogController = null;
      this.orderNo = '';
      this.useRefreshPlaySource(); // 重新取详情（已购，拿到完整播放地址）并播放完整歌曲
    }).finally(() => {
      this.buyLoading = false;
    });
  }

  /**
   * @description: 购买成功后清掉详情缓存并重置播放器，idle 回调会重新取详情（isPurchased=true）设置完整播放地址并播放
   * @date: 2026-12-31 23:40
   * @author wuwenqiang
   */
  useRefreshPlaySource() {
    this.currentDetail = null;
    this.musicStorage.audio?.reset();
  }

  /**
   * @description: 取歌曲的实际播放地址：localPlayUrl 为空说明是会员歌曲且当前用户不是会员，改用试听地址 localPreviewUrl
   * 遗留问题：会员购买、到期提醒、试听结束引导开通会员等尚未处理
   * @date: 2026-11-19 21:10
   * @author wuwenqiang
   */
  usePlayUrl(detail:MusicInterface):string {
    return detail.localPlayUrl || detail.localPreviewUrl || '';
  }

  /**
   * @description: 是否试听版本（接口返回 isPreview，或 localPlayUrl 为空改用试听地址）
   * @date: 2026-11-19 21:11
   * @author wuwenqiang
   */
  useIsPreview(detail:MusicInterface):boolean {
    return detail.isPreview === true || !detail.localPlayUrl;
  }

  /**
   * @description: 取详情后设置播放地址与总时长；详情缺失、播放地址为空、总时长为空时跳过这首歌
   * @date: 2026-11-19 20:33
   * @author wuwenqiang
   */
  async useSetPlaySource() {
    if (this.settingSource) return; // 正在设置中：idle 回调与跳过歌曲后的主动调用只执行一次
    this.settingSource = true;
    const detail = await this.useMusicDetail();
    const playUrl = detail ? this.usePlayUrl(detail) : '';
    if (detail == null || !playUrl || !detail.duration) {
      // 取不到详情 / 播放地址（含试听地址）都为空 / 总时长为空 → 跳过这首
      this.settingSource = false;
      this.useSkipMusic();
      return;
    }
    this.skipCount = 0;
    this.isPreview = this.useIsPreview(detail);
    this.duration = detail.duration * 1000; // duration 单位是秒，页面按毫秒计算进度与播放位置
    const audio = this.musicStorage.audio;
    if (audio) {
      // 试听只有一半时长，播完要直接下一首，不能交给原生 loop 重播
      audio.loop = this.musicStorage.loop === LoopMode.REPEAT && !this.isPreview;
      audio.url = HOST + playUrl;
    }
    this.settingSource = false;
  }

  /**
   * @description: 跳过当前歌曲（总时长/播放地址无效，或试听播放完毕），不受当前循环模式影响
   * @date: 2026-11-19 20:34
   * @author wuwenqiang
   */
  useSkipMusic() {
    const total = this.musicStorage.musicList.length;
    this.skipCount++;
    if (total <= 1 || this.skipCount > total) {
      // 只有一首，或整张列表都被跳过一遍：停止播放，避免死循环
      this.skipCount = 0;
      this.musicStorage.isPlaying = false;
      this.musicStorage.audio?.pause();
      return;
    }
    if (this.musicStorage.loop === LoopMode.RANDOM && this.musicStorage.playList.length > 0) {
      const randomIndex = Math.floor(Math.random() * this.musicStorage.playList.length);
      this.musicStorage.playIndex = this.musicStorage.musicList.findIndex(item => item.id === this.musicStorage.playList[randomIndex].id);
    } else if (this.musicStorage.playIndex >= total - 1) {
      this.musicStorage.playIndex = 0;
    } else {
      this.musicStorage.playIndex = Math.max(this.musicStorage.playIndex, -1) + 1;
    }
    this.useTabMusic();
    // 播放器本来就在 idle 状态时 reset 不会再触发 idle 回调，这里主动取新歌的详情
    this.useSetPlaySource();
  }

  onMusicChange(){
    this.useLyric();
    this.useIsMusicFavorite();
  }


  /**
   * @description: 从待播放列表中移除一首歌
   * @date: 2024-06-05 22:18
   * @author wuwenqiang
   */
  removeMusic(){
    if(this.switchMode === SwitchEnum.PREV)return;
    const index = this.musicStorage.playList.findIndex(item => item.id === this.musicStorage.musicItem?.id);
    if(index !== -1)this.musicStorage.playList.splice(index,1);
    const recordIndex =  this.musicStorage.recordList.findIndex(item => item.id === this.musicStorage.musicItem?.id);
    if(recordIndex !== -1){
      this.musicStorage.recordList.splice(recordIndex,1);
    }
    this.musicStorage.recordList.push(this.musicStorage.musicItem as MusicInterface);// 新播放的歌曲永远都置于栈底
  }

  useLyric(){
    if (!this.musicStorage.musicItem?.lyrics) return;// 如果有歌词
    this.lyric = new Lyric(this.musicStorage.musicItem.lyrics, (line:LineInterface) => {
      // 滚动到相对应的歌词
      this.scroller.scrollToIndex(line.lineNum);
      // 当前播放的歌词下标
      this.currentLineNum = line.lineNum??0;
    })
  }

  // 注册avplayer回调函数
  setAVPlayerCallback() {
    // seek操作结果回调函数
    this.musicStorage.audio?.off('timeUpdate');

    // 状态机变化回调函数
    if(!this.musicStorage.isInitPlayer){
      this.musicStorage.isInitPlayer = true;
      this.musicStorage.audio?.on('stateChange', async (state:string) => {
        switch (state) {
          case 'idle': // 成功调用reset接口后触发该状态机上报
            // 列表接口不返回播放地址，切歌后重新取详情再设置 url（设置 url 后会走 initialized → prepare）
            this.useSetPlaySource();
            break;
          case 'initialized': // avplayer 设置播放源后触发该状态上报
            this.musicStorage.audio?.prepare();
            break;
          case 'prepared': // prepare调用成功后上报该状态机
            this.musicStorage.audio?.play().then(() => {
              // 记录本次播放记录id，播完/切歌/退出 app 时用它上报播放时长
              insertMusicRecordService(this.musicStorage.musicItem?.id ?? -1, this.musicStorage.musicItem?.categoryId).then((res) => {
                this.musicStorage.recordId = res.data?.id ?? 0;
                this.musicStorage.playDuration = 0;
              });
            }); // 调用播放接口开始播放
            break;
          case 'playing': // play成功调用后触发该状态机上报
            this.musicStorage.isPlaying = true;
            break;
          case 'paused': // pause成功调用后触发该状态机上报
            this.musicStorage.isPlaying = false;
            break;
          case 'completed': // 播放结束后触发该状态机上报
            this.useReportPlayDuration(); // 播完先上报本次播放时长
            if (this.isPreview) {
              // 试听只有总时长的一半，播完直接播放下一首
              this.useSkipMusic();
            } else if (this.musicStorage.loop === LoopMode.REPEAT) {
              // 单曲循环：原生 loop 会自动重播当前歌曲，每循环一遍上报一次播放记录
              insertMusicRecordService(this.musicStorage.musicItem?.id ?? -1, this.musicStorage.musicItem?.categoryId).then((res) => {
                this.musicStorage.recordId = res.data?.id ?? 0; // 新一轮循环用新的记录id
                this.musicStorage.playDuration = 0;
              });
            } else {
              this.useTabNextMusic();
            }
            break;
          case 'stopped': // stop接口成功调用后触发该状态机上报
            this.musicStorage.isPlaying = false;
            break;
          case 'released':
            this.musicStorage.isPlaying = false;
            break;
        }
      });
    }

    // 当前播放时长
    this.musicStorage.audio?.on('timeUpdate',(millisecond:number)=>{
      this.currentTime = millisecond;
      this.musicStorage.playDuration = Math.floor(millisecond / 1000); // 播放时长（秒），上报时用
      this.angle += 5;
      if(this.angle === 360)this.angle = 0;
      if(this.duration){
        this.progress = Math.ceil((this.currentTime / this.duration) * 100)
      }
      this.lyric?.seek(Math.floor(millisecond));// 歌词跳转到对应的时间线
    })
  }

  /**
   * @description: 上报本次播放时长（播完 / 切歌时调用；同一条播放记录只上报一次）
   * @date: 2026-12-24 23:45
   * @author wuwenqiang
   */
  useReportPlayDuration() {
    const recordId = this.musicStorage.recordId ?? 0;
    const playDuration = this.musicStorage.playDuration ?? 0;
    if (recordId > 0 && playDuration > 0) {
      updateMusicRecordPlayDurationService(recordId, playDuration);
    }
    this.musicStorage.recordId = 0; // 已上报，清空避免重复上报
    this.musicStorage.playDuration = 0;
  }

  /**
   * @description: 切换音乐
   * @date: 2024-06-05 23:38
   * @author wuwenqiang
   */
  async useTabMusic(){
    this.useReportPlayDuration(); // 切歌前先把上一首的播放时长上报
    this.musicStorage.musicItem = this.musicStorage.musicList[this.musicStorage.playIndex];
    this.musicStorage.audio?.reset();
    this.removeMusic();
    this.musicModel = this.musicStorage.musicItem;
    useUpdateStorage(this.musicStorage);
  }

  /**
   * @description: 切换上一首音乐
   * @date: 2024-06-15 16:11
   * @author wuwenqiang
   */
  useTabPrevMusic = async () => {
    this.switchMode = SwitchEnum.PREV;
    if(this.musicStorage.loop === LoopMode.RANDOM && this.musicStorage.recordList.length > 1){
      // 随机播放切换到上一曲播放的音乐
      this.musicStorage.playIndex = this.musicStorage.musicList.findIndex(item => item.id === this.musicStorage.recordList[this.musicStorage.recordList.length - 2].id)
      this.musicStorage.recordList.pop();
    }else if(this.musicStorage.playIndex === 0){
      this.musicStorage.playIndex = this.musicStorage.musicList.length - 1;
    }else{
      this.musicStorage.playIndex--;
    }
    this.useTabMusic();
  }

  /**
   * @description: 切下一首音乐
   * @date: 2024-06-15 16:11
   * @author wuwenqiang
   */
  useTabNextMusic = async () => {
    if(this.musicStorage.loop === LoopMode.REPEAT)return;
    if(this.musicStorage.loop === LoopMode.RANDOM){
      const randomIndex = Math.floor(Math.random() * this.musicStorage.playList.length);
      this.musicStorage.playIndex = this.musicStorage.musicList.findIndex(item => item.id === this.musicStorage.playList[randomIndex].id);
    }else if(this.musicStorage.playIndex === this.musicStorage.musicList.length - 1){
      this.musicStorage.playIndex = 0;
    }else{
      this.musicStorage.playIndex++;
    }
    this.useTabMusic();
  }

  /**
   * @description: 切下一首音乐
   * @date: 2024-06-15 16:11
   * @author wuwenqiang
   */
  async useRandomMusic(){
    const randomIndex = Math.floor(Math.random() * this.musicStorage.playList.length);
    this.musicStorage.playIndex = this.musicStorage.musicList.findIndex(item => item.id === this.musicStorage.playList[randomIndex].id);
    this.useTabMusic();
  }

  /**
   * @description: 弹出循环模式选择
   * @date: 2024-06-15 16:11
   * @author wuwenqiang
   */
  @Builder popupBuilder(){
    Column(){
      Row(){
        Image($r('app.media.icon_music_order'))
          .width(size.smallIcon)
          .aspectRatio(1)
        Text('顺序播放').margin({left:size.smallGap}).fontColor(colors.white)
      }.padding(size.middleGap).onClick(()=>{
        this.showPopupLoopMode = false;
        if(this.musicStorage.audio)this.musicStorage.audio.loop = false;
        this.musicStorage.loop = LoopMode.ORDER;
        useUpdateStorage(this.musicStorage);
      })
      Row(){
        Image($r('app.media.icon_music_loop'))
          .width(size.smallIcon)
          .aspectRatio(1)
        Text('单曲循环').margin({left:size.smallGap}).fontColor(colors.white)
      }.padding(size.middleGap).onClick(()=>{
        this.showPopupLoopMode = false;
        // 试听版本只有一半时长，不能交给原生 loop 重播
        if(this.musicStorage.audio)this.musicStorage.audio.loop = !this.isPreview;
        this.musicStorage.loop = LoopMode.REPEAT;
        useUpdateStorage(this.musicStorage);
      })
      Row(){
        Image($r('app.media.icon_music_random'))
          .width(size.smallIcon)
          .aspectRatio(1)
        Text('随机播放').margin({left:size.smallGap}).fontColor(colors.white)
      }.padding(size.middleGap).onClick(()=>{
        this.showPopupLoopMode = false;
        if(this.musicStorage.audio)this.musicStorage.audio.loop = false
        this.musicStorage.loop = LoopMode.RANDOM;
        useUpdateStorage(this.musicStorage);
      })
    }
  }

  /**
   * @description: 添加点赞或取消点赞
   * @date: 2024-05-12 11:45
   * @author wuwenqiang
   */
  useLike = () => {
    if (this.loading) return;
    this.loading = true;
    if (this.musicModel.isLike === 1) {
      deleteMusicLikeService(this.musicModel.id).then((res) => {
        if (res.data > 0) {
          this.musicModel.isLike = 0;
          useUpdateStorage(this.musicStorage);
          promptAction.showToast({
            message: "取消点赞成功",
            duration: 2000,
            bottom: px2vp(display.getDefaultDisplaySync().height) / 2
          });
          emitter.emit(LIKE_INNER_EVENT,{data:this.musicModel})
        }
      }).finally(() => this.loading = false)
    } else {
      insertMusicLikeService(this.musicModel.id).then(res => {
        if (res.data > 0) {
          this.musicModel.isLike = 1;
          useUpdateStorage(this.musicStorage);
          promptAction.showToast({
            message: "添加收藏成功",
            duration: 2000,
            bottom: px2vp(display.getDefaultDisplaySync().height) / 2
          });
          emitter.emit(LIKE_INNER_EVENT,{data:this.musicModel});
        }
      }).finally(() => this.loading = false)
    }
  }

  /**
   * @description: 收藏或者取消收藏
   * @date: 2024-07-01 21:21
   * @author wuwenqiang
   */
  useFavorite = () => {
    if (!this.favoriteDialogController) {
      this.favoriteDialogController = new CustomDialogController({
        customStyle: true,
        builder: BottomDialogComponent({
          dialogHeight: '80%',
          builder: this.favoriteBuilder.bind(this)
        }),
        alignment: DialogAlignment.Bottom,
      })
    }
    this.favoriteDialogController.open();
  }

  /**
   * @description: 收藏或者取消收藏
   * @date: 2024-07-02 21:34
   * @author wuwenqiang
   */
  onFavorite = (isFavorite:boolean) => {
    this.favoriteDialogController?.close();
    this.isFavorite = isFavorite;
  }

  /**
   * @author: wuwenqiang
   * @description: 收藏夹
   * @date: 2024-07-01 21:45
   */
  @Builder favoriteBuilder(){
    FavoriteComponent({musicId:this.musicModel.id,isFavorite:this.isFavorite,onFavorite:this.onFavorite})
  }

  /**
   * @description: 评论弹窗
   * @date: 2024-06-30 14:36
   * @author wuwenqiang
   */
  useComment = () => {
    if (!this.commentDialogController) {
      this.commentDialogController = new CustomDialogController({
        customStyle: true,
        builder: BottomDialogComponent({
          dialogHeight: '80%',
          builder: this.commentBuilder.bind(this)
        }),
        alignment: DialogAlignment.Bottom,
      })
    }
    this.commentDialogController.open();
  }

  /**
   * @author: wuwenqiang
   * @description: 创建评论
   * @date: 2024-05-25 16:30
   */
  @Builder commentBuilder() {
    CommentComponent({commentListStr:'' ,relationId: this.musicModel.id, type: SocialEnum.MUSIC.toString() })
  }

  /**
   * @description: 查询音乐是否收藏
   * @date: 2024-06-25 22:08
   * @author wuwenqiang
   */
  useIsMusicFavorite = () => {
    this.isFavorite = false;
    isMusicFavoriteService(this.musicModel.id!).then(res => this.isFavorite = Boolean(res.data));
  }

  /**
   * @description: 改变播放时间
   * @date: 2024-07-09 22:49
   * @author wuwenqiang
   */
  useChangeProgress(value:number){
    this.musicStorage.audio?.seek(this.duration * value / 100);
  }

  /**
   * @description: 分享
   * @date: 2024-07-14 06:54
   * @author wuwenqiang
   */
  useShare = () => {
    router.pushUrl({
      url: 'pages/MusicSharePage', // 目标url
      params: {
        musicItem: this.musicStorage.musicItem
      }
    });
  }

  build(){
    Stack(){
      Column({space:size.middleGap}){
        Text(this.musicStorage.musicItem?.songName)
          .margin({top:size.middleGap,bottom:size.middleGap})
          .fontColor(colors.white)
          .fontSize(size.bigFont)
        Row(){
          Row(){
            Image(HOST + this.musicStorage.musicItem?.cover)
              .width('100%')
              .aspectRatio(1)
              .borderRadius(this.circleSize - size.smallGap * 12)
          }.linearGradient({
            direction: GradientDirection.Top, // 渐变方向
            repeating: true, // 渐变颜色是否重复
            colors: [[0x000000, 0.0], [0x333333, 0.5], [0x000000, 1]] // 数组末尾元素占比小于1时满足重复着色效果
          })
          .width(this.circleSize - size.smallGap * 2)
          .aspectRatio(1)
          .rotate({ angle: this.angle })
          .padding(size.smallGap * 5)
          .borderRadius(this.circleSize - size.smallGap * 2)
        }
        .border({
          width: size.smallGap,
          color: colors.playerOuterCircleColor,
          style: BorderStyle.Solid
        })
        .borderRadius(this.circleSize)
        .width('80%')
        .aspectRatio(1)

        // 歌词
        if(this.lyric?.lines?.length??0 > 0){
          // 歌词列表
          List({space:size.miniGap,scroller:this.scroller}) {
            ForEach(this.lyric?.lines, (item: LineInterface, index: number) => {
              ListItem(){
                Text(item.txt)
                  .fontColor(colors.white)
                  .opacity(this.currentLineNum === index ? 1 : size.opacity)
                  .alignSelf(ItemAlign.Center)
              }.width('100%')
            })
          }
          .width('100%')
          .layoutWeight(1)
        }else{
          Row(){
            Text("暂无歌词").fontColor(colors.white).opacity(size.opacity)
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
        }
        Text(this.musicStorage.musicItem?.authorName).width('80%').fontColor(colors.white)
        Row(){
          Image(this.musicModel.isLike ? $r('app.media.icon_collection_active') : $r('app.media.icon_music_collect'))
            .width(size.middleIcon)
            .aspectRatio(1)
            .onClick(this.useLike)
          Image($r('app.media.icon_share_music'))
            .width(size.middleIcon)
            .aspectRatio(1)
            .onClick(this.useShare)
          Image($r('app.media.icon_music_comments'))
            .width(size.middleIcon)
            .aspectRatio(1)
            .onClick(this.useComment)
          Image(this.isFavorite ? $r('app.media.icon_full_star') : $r('app.media.icon_favorite'))
            .width(size.middleIcon)
            .aspectRatio(1)
            .onClick(this.useFavorite)
          // 会员单曲：会员或已购显示 active（不可点），否则显示 icon_vip（点击购买）
          if (this.needVip === 1) {
            Image(this.useVipActive() ? $r('app.media.icon_vip_active') : $r('app.media.icon_vip'))
              .width(size.middleIcon)
              .aspectRatio(1)
              .onClick(() => {
                if (!this.useVipActive()) {
                  this.useBuyMusic();
                }
              })
          }
        }.width('80%').justifyContent(FlexAlign.SpaceBetween)
        Row({space:size.smallGap}){
          Text(this.currentTime ? formatSecond(this.currentTime/1000) : '00:00').fontColor(colors.white)
          Slider({value:this.progress})
            .selectedColor(colors.white)
            .layoutWeight(1)
            .onChange((value:number) => this.useChangeProgress(value))
          Text(this.duration ? formatSecond(this.duration/1000) : '00:00').fontColor(colors.white)
        }.width('80%').alignItems(VerticalAlign.Center)

        Row(){
          Image(this.loopMode[this.musicStorage.loop])
            .width(size.middleIcon)
            .aspectRatio(1)
            .onClick(()=>{
              this.showPopupLoopMode = true;
            }).bindPopup(this.showPopupLoopMode, {
            builder: this.popupBuilder,
            placement: Placement.Top,
            popupColor: colors.popupBackgroundColor,
            enableArrow: true,
            showInSubWindow: false,
            onStateChange: (e) => {
              if (!e.isVisible) {
                this.showPopupLoopMode = false
              }
            }
          })
          Image($r('app.media.icon_music_prev'))
            .width(size.middleIcon)
            .aspectRatio(1)
            .onClick(this.useTabPrevMusic)
          Row(){
            Image(this.musicStorage.isPlaying ? $r('app.media.icon_music_playing') : $r('app.media.icon_music_play_white')).width(size.middleIcon).aspectRatio(1)
          }
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          .width(size.bigAvater)
          .aspectRatio(1)
          .borderRadius(size.bigAvater)
          .border({
            width: 2,
            color: colors.white,
            style: BorderStyle.Solid
          }).onClick(()=>{
            this.musicStorage.isPlaying = !this.musicStorage.isPlaying;
            this.musicStorage.isPlaying ? this.musicStorage.audio?.play() : this.musicStorage.audio?.pause()
          })
          Image($r('app.media.icon_music_next'))
            .width(size.middleIcon)
            .aspectRatio(1)
            .onClick(this.useTabNextMusic)
          Image($r('app.media.icon_music_play_menu')).width(size.middleIcon).aspectRatio(1)
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceAround)
        .margin({bottom:size.middleGap})
      }
      .backgroundImage(HOST + this.musicStorage.musicItem?.cover,ImageRepeat.NoRepeat)
      .backgroundImagePosition({x:0,y:0})
      .backgroundImageSize({width:'100%',height:'100%'})
      .backdropBlur(200)
      .alignItems(HorizontalAlign.Center)
      .height('100%')
      .width('100%')

      Image($r("app.media.icon_back"))
        .width(size.smallIcon)
        .height(size.smallIcon)
        .position({x:size.middleGap,y:size.middleGap})
        .opacity(size.opacity)
        .onClick(()=>{
        router.back()
      })
    }.width("100%").height("100%")

  }
}