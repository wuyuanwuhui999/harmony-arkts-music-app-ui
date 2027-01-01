import * as colors from '../theme/color';
import * as size from '../theme/size';

/**
 * @description: 通用确认弹窗（标题 + 可选正文 + 取消/确定按钮）
 * @date: 2024-01-14 21:47
 * @author wuwenqiang
 */
@CustomDialog
export default struct DialogComponent {
  controller: CustomDialogController
  cancel: () => void = () => {
  }
  confirm: () => void = () => {
  };
  title: string = ""
  content: string = "" // 正文内容（多行文本，可选）
  cancelText: string = '取消'
  confirmText: string = '确定'

  build() {
    Column() {
      Text(this.title)
        .padding(size.middleGap * 2)
      if (this.content) {
        Text(this.content)
          .fontSize(size.middleFont)
          .fontColor(colors.gray)
          .textAlign(TextAlign.Center)
          .padding({ left: size.middleGap, right: size.middleGap, bottom: size.middleGap })
      }
      Row() {
        Text(this.cancelText)
          .onClick(() => {
            this.controller.close()
            this.cancel()
          })
          .flexGrow(1)
          .textAlign(TextAlign.Center)
          .backgroundColor(colors.white)
          .fontColor(Color.Black)
        Divider().height('100%').width(1).backgroundColor(colors.pageBackground)
        Text(this.confirmText)
          .onClick(() => {
            this.confirm()
          })
          .flexGrow(1)
          .textAlign(TextAlign.Center)
          .backgroundColor(colors.white)
          .fontColor(Color.Red)
      }.border({
        width: {
          top: 1,
        },
        color: {
          top: colors.pageBackground
        },
        style: {
          top: BorderStyle.Solid
        }
      }).alignItems(VerticalAlign.Center).width('100%').height(size.dialogBtnHeight)
    }
    .width('100%')
    .backgroundColor(colors.white)
    .borderRadius(size.middleBorderRaduis)
    .margin({ left: size.middleGap, right: size.middleGap })
  }
}