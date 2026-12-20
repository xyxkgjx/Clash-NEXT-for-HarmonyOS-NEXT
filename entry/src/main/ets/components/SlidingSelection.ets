// Positions are in item steps. Keep the fractional part until the gesture ends.
export function selectionPosition(point: number, pitch: number, gap: number, grab: number, count: number): number {
  const offset = (point - grab - (pitch - gap) / 2) / pitch;
  return Math.max(0, Math.min(count - 1, offset));
}

@Component
export struct SlidingSelection {
  @Prop selected: number;
  @Prop count: number;
  @Prop vertical: boolean = false;
  @Prop gap: number;
  @Prop itemHeight: number;
  @Prop radius: number;
  @Prop fill: string;
  @Prop indicatorStroke: string;
  @BuilderParam items: () => void;
  onPreview: (index: number) => void = () => {};
  onSelect: (index: number) => void = () => {};

  @State private span: number = 0;
  @State private drag: number = -1;
  private grabOffset: number = 0;
  private pointerDown: boolean = false;
  private mouseDown: boolean = false;

  private pitch(): number {
    return this.vertical ? this.itemHeight + this.gap : (this.span + this.gap) / this.count;
  }

  private indicatorOffset(): number {
    return (this.drag < 0 ? this.selected : this.drag) * this.pitch();
  }

  private move(event: GestureEvent, start: boolean): void {
    if (event.sourceTool === SourceTool.TOUCHPAD) { return; }
    const finger = event.fingerList[0];
    if ((!this.pointerDown && !this.mouseDown) || (!start && this.drag < 0)) { return; }
    if (!finger || (!this.vertical && this.span <= 0)) { return; }
    const point = this.vertical ? finger.localY : finger.localX;
    const pitch = this.pitch();
    if (start) {
      const down = point - (this.vertical ? event.offsetY : event.offsetX);
      const distance = down - (this.selected * pitch + (pitch - this.gap) / 2);
      // Preserve the grip when dragging the active pill from either edge.
      if (Math.abs(distance) > (pitch - this.gap) / 2) { return; }
      this.grabOffset = distance;
    }
    const next = selectionPosition(point, pitch, this.gap, this.grabOffset, this.count);
    if (Math.round(next) !== Math.round(this.drag)) { this.onPreview(Math.round(next)); }
    this.drag = next;
  }

  private finish(cancel: boolean): void {
    if (this.drag < 0) { return; }
    const target = Math.round(this.drag);
    if (!cancel && target !== this.selected) { this.onSelect(target); }
    this.onPreview(-1);
    this.drag = -1;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.vertical || this.span > 0) {
        Column()
          .width(this.vertical ? '100%' : Math.max(0, this.pitch() - this.gap))
          .height(this.itemHeight)
          .borderRadius(this.radius)
          .backgroundColor(this.fill)
          .border({ width: 1, color: this.indicatorStroke })
          .translate({ x: this.vertical ? 0 : this.indicatorOffset(), y: this.vertical ? this.indicatorOffset() : 0 })
          .animation({ duration: this.drag < 0 ? 190 : 0, curve: Curve.EaseOut })
          .hitTestBehavior(HitTestMode.None)
      }
      this.items()
    }
    .width('100%')
    .height(this.vertical ? this.count * (this.itemHeight + this.gap) - this.gap : this.itemHeight)
    .onAreaChange((_: Area, area: Area) => { this.span = Number(area.width); })
    .onTouch((ev: TouchEvent) => {
      if (ev.type === TouchType.Down) { this.pointerDown = true; }
      if (ev.type === TouchType.Up || ev.type === TouchType.Cancel) { this.pointerDown = false; }
    })
    .onMouse((ev: MouseEvent) => {
      if (ev.action === MouseAction.Press) { this.mouseDown = ev.button === MouseButton.Left; }
      if (ev.action === MouseAction.Release) { this.mouseDown = false; }
    })
    .priorityGesture(PanGesture({ direction: this.vertical ? PanDirection.Vertical : PanDirection.Horizontal, distance: 3 })
      .onActionStart((event: GestureEvent) => this.move(event, true))
      .onActionUpdate((event: GestureEvent) => this.move(event, false))
      .onActionEnd(() => this.finish(false))
      .onActionCancel(() => this.finish(true)))
  }
}
