#include "app.h"
#include "util.h"

// power値と走行速度の対応を測るためのアプリ
// 一定時間だけ両輪を回して停止し、左右の回転角と電圧を表示する

const int left_motor = EV3_PORT_A;
const int right_motor = EV3_PORT_C;

#define DR_POWER 20              // 測定するpower値
#define WHEEL_DIAMETER_MM 58     // 車輪直径（実測値）
#define START_DELAY_MS 2000      // ボタンを押してから走り出すまで
#define POLL_MS 10               // 監視の周期
#define SETTLE_MS 500            // 回転角がこの時間変わらなければ停止とみなす
#define SETTLE_LIMIT_MS 5000     // 停止を待つ上限

static const int drive_ms[] = { 2000, 4000, 6000 };
#define DRIVE_NUM ((int)(sizeof(drive_ms) / sizeof(drive_ms[0])))

static char line_buf[25];

static void delay_ms(int ms) {
  dly_tsk((RELTIM)ms * 1000U);   // dly_tskの単位はマイクロ秒
}

static int elapsed_ms(SYSTIM from) {
  SYSTIM now;
  get_tim(&now);                 // get_timの単位はマイクロ秒
  return (int)((now - from) / 1000U);
}

// 車輪の回転角（度）を走行距離（mm）へ換算する
static int count_to_mm(int count) {
  return (int)(count * 3.14159f * WHEEL_DIAMETER_MM / 360.0f + 0.5f);
}

static void wait_release(void) {
  while( ev3_button_is_pressed(ENTER_BUTTON)
      || ev3_button_is_pressed(LEFT_BUTTON)
      || ev3_button_is_pressed(RIGHT_BUTTON) ) {
    delay_ms(POLL_MS);
  }
  delay_ms(50);
}

static void driver_forward(void) {
  ev3_motor_set_power(left_motor, DR_POWER);
  ev3_motor_set_power(right_motor, DR_POWER);
}

// sample04-01-stmと同じくブレーキなしで止める
static void driver_stop(void) {
  ev3_motor_stop(left_motor, false);
  ev3_motor_stop(right_motor, false);
}

static void show_select(int index) {
  snprintf(line_buf, sizeof(line_buf), "P%d  < %ds >",
           DR_POWER, drive_ms[index] / 1000);
  msg_f(line_buf, 1);
}

// 左右ボタンで時間を選び、中央ボタンで決定する
static int select_drive(int index) {
  show_select(index);
  while( true ) {
    if( ev3_button_is_pressed(ENTER_BUTTON) ) {
      wait_release();
      return index;
    }
    if( ev3_button_is_pressed(LEFT_BUTTON) ) {
      index = (index + DRIVE_NUM - 1) % DRIVE_NUM;
      show_select(index);
      wait_release();
    } else if( ev3_button_is_pressed(RIGHT_BUTTON) ) {
      index = (index + 1) % DRIVE_NUM;
      show_select(index);
      wait_release();
    }
    delay_ms(POLL_MS);
  }
}

static void wait_settled(void) {
  int left = ev3_motor_get_counts(left_motor);
  int right = ev3_motor_get_counts(right_motor);
  int still = 0;

  for( int t = 0; t < SETTLE_LIMIT_MS && still < SETTLE_MS; t += POLL_MS ) {
    delay_ms(POLL_MS);
    int l = ev3_motor_get_counts(left_motor);
    int r = ev3_motor_get_counts(right_motor);
    still = ( l == left && r == right ) ? still + POLL_MS : 0;
    left = l;
    right = r;
  }
}

static void measure(int duration_ms) {
  for( int line = 2; line <= 5; line++ ) {
    clear_f(line);
  }
  msg_f("ready...", 2);
  delay_ms(START_DELAY_MS);

  ev3_motor_reset_counts(left_motor);
  ev3_motor_reset_counts(right_motor);
  msg_f("running", 2);

  SYSTIM start;
  bool_t aborted = false;
  get_tim(&start);
  driver_forward();
  while( elapsed_ms(start) < duration_ms ) {
    if( ev3_button_is_pressed(ENTER_BUTTON) ) {   // 走行中の中央ボタンで中止
      aborted = true;
      break;
    }
    delay_ms(POLL_MS);
  }
  int voltage = ev3_battery_voltage_mV();         // 走行中の電圧
  driver_stop();
  int actual_ms = elapsed_ms(start);
  int stop_l = ev3_motor_get_counts(left_motor);  // 停止を指令した時点
  int stop_r = ev3_motor_get_counts(right_motor);

  wait_settled();
  int end_l = ev3_motor_get_counts(left_motor);   // 完全に止まった時点
  int end_r = ev3_motor_get_counts(right_motor);

  if( aborted ) {
    msg_f("aborted", 2);
    wait_release();
    return;
  }

  snprintf(line_buf, sizeof(line_buf), "%dms %dmV", actual_ms, voltage);
  msg_f(line_buf, 2);
  snprintf(line_buf, sizeof(line_buf), "S L%d R%d", stop_l, stop_r);
  msg_f(line_buf, 3);
  snprintf(line_buf, sizeof(line_buf), "E L%d R%d", end_l, end_r);
  msg_f(line_buf, 4);
  snprintf(line_buf, sizeof(line_buf), "mm L%d R%d",
           count_to_mm(end_l), count_to_mm(end_r));
  msg_f(line_buf, 5);
}

void main_task(intptr_t unused) {
  int index = 0;

  init_f("speed-test-01");
  ev3_motor_config(left_motor, LARGE_MOTOR);
  ev3_motor_config(right_motor, LARGE_MOTOR);

  while( true ) {
    index = select_drive(index);
    measure(drive_ms[index]);
  }
}
