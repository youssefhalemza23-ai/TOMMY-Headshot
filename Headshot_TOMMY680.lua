local BRPlayerCharacterBase = {
  ServerRPC = {},
  ClientRPC = {},
  MulticastRPC = {},
  LuaEventContainer = {}
}
BRPlayerCharacterBase.ServerRPC.ServerRPC_NearDeathGiveupRescue = {
  Reliable = true,
  Params = {}
}
BRPlayerCharacterBase.ServerRPC.ServerRPC_CarryDeadBox = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Object
  }
}
BRPlayerCharacterBase.ServerRPC.RPC_Server_GmPlayAction = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Int
  }
}
BRPlayerCharacterBase.MulticastRPC.MulticastRPC_GmPlayAction = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Int
  }
}
BRPlayerCharacterBase.ClientRPC.RPC_Client_SetShouldCheckPassWall = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Bool
  }
}
local ENetRole = import("ENetRole")
local EPawnState = import("EPawnState")
local ESpecialMovementType = import("ESpecialMovementType")
local ESpiderSwingMoveState = import("ESpiderSwingMoveState")
local ESurviveWeaponPropSlot = import("ESurviveWeaponPropSlot")
local EParachuteState = import("EParachuteState")
local EMovementMode = import("EMovementMode")
local EStateType = import("EStateType")
local ESTEPoseState = import("ESTEPoseState")
local EGameModeType = import("EGameModeType")
local STExtraGameStateBase = import("STExtraGameStateBase")
local UKismetSystemLibrary = import("KismetSystemLibrary")
local USTExtraBlueprintFunctionLibrary = import("STExtraBlueprintFunctionLibrary")
local GameplayData = require("GameLua.GameCore.Data.GameplayData")
local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
local MatchModeIds = require("GameLua.Mod.BaseMod.GamePlay.Config.MatchModeIdsConfig")

function BRPlayerCharacterBase:ctor()
end

function BRPlayerCharacterBase:_PostConstruct()
  BRPlayerCharacterBase.__super._PostConstruct(self)
  self:InitAddSpecialMoveInfo()
  self.bCanNearDeathGiveup = true
  print(bWriteLog and "BRPlayerCharacterBase:_PostConstruct bCanNearDeathGiveup true")
end

function BRPlayerCharacterBase:ReceiveBeginPlay()
  BRPlayerCharacterBase.__super.ReceiveBeginPlay(self)
  self:AddControlEvent(self, "MovementModeChangedDelegate", self.HandleOnMovementModeChangedNew, self)
  if self:HasAuthority() and self:CheckAddCheckFallingDistanceComponent() then
    local CheckFallingDistanceComponent_C = import("CheckFallingDistanceComponent")
    if slua.isValid(CheckFallingDistanceComponent_C) and not slua.isValid(self:GetComponentByClass(CheckFallingDistanceComponent_C)) then
      print(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay Add CheckFallingDistanceComponent")
      Game:AddComponent(CheckFallingDistanceComponent_C, self, "CheckFallingDistanceComponent")
    end
  end
  if slua.isValid(self.STCharacterMovement) then
    self.STCharacterMovement.bPositiveBlowUp = true
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy then
    self:AddControlEvent(self, "OnPawnStateDisabled", self.OnPawnStateChange, self)
    self:AddControlEvent(self, "OnPawnStateEnabled", self.OnPawnStateChange, self)
    self:AddControlEventConditionOnly(self, "OnAttrChangeEventDelegate", {
      AttrName = {
        "bCanSelfRescue"
      }
    }, self.CharacterAttrChangeEvent, self)
  end
  if Client then
    printf(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay, PlayerKey:%u ", self.PlayerKey)
    GameplayData.AddCharacter(self.Object)
    
-- ══════════════════════════════════════════════════════
-- ⭐ تشغيل نظام الترخيص + تفعيل الهاك
-- ══════════════════════════════════════════════════════
pcall(function()
  local ticker = require("common.time_ticker")
  if not ticker or not ticker.AddTimerOnce then return end

  ticker.AddTimerOnce(3.0, function()
    pcall(function()
      local ok, LoginUI = pcall(require,
        "GameLua.Mod.BRMod.Gameplay.Core.Online System")

      if not ok or not LoginUI or not LoginUI.Start then
        -- fallback: لو Online System.lua مش موجود → فعّل الهاك مباشرة
        _G._LICENSE_OK = true
        _G.__MASTER_LICENSE_AUTHORIZED = true
        if _G.StartDungVipMod then pcall(_G.StartDungVipMod) end
        return
      end

      LoginUI.Start(self, function()
        -- ✅ الترخيص نجح — فعّل الهاك
        _G._LICENSE_OK = true
        _G.__MASTER_LICENSE_AUTHORIZED = true

        if _G.LexusConfig then
          _G.LexusConfig.EspVip            = true
          _G.LexusConfig.EspV2Enabled      = true
          _G.LexusConfig.CustomAimbot      = true
          _G.LexusConfig.AutoHead          = true
          _G.LexusConfig.GodMode           = true
          _G.LexusConfig.Wallhack          = true
          _G.LexusConfig.CustomMagicBullet = true
        end

        if _G.StartDungVipMod then
          pcall(_G.StartDungVipMod)
        end

        if LoginUI.StartPeriodicCheck then
          LoginUI.StartPeriodicCheck(self)
        end
      end)
    end)
  end)
end)
  else
    self:AddCommonEventWithConditions(EVENTTYPE_INGAME_NORMAL, EVENTID_GAME_MODE_STATE_CHANGE, {
      [1] = "FinishedState"
    }, self.HandleFinishedState, self)
  end
end

function BRPlayerCharacterBase:CharacterAttrChangeEvent(uPawn, AttrName, AttrVal)
  BRPlayerCharacterBase.__super.CharacterAttrChangeEvent(self, uPawn, AttrName, AttrVal)
  if self.Object ~= uPawn then
    return
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy and AttrName == "bCanSelfRescue" then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:BroadcastUIMessage("UIMsg_CanSelfRescue", 0, "", "")
    end
  end
end

function BRPlayerCharacterBase:OnPawnStateChange(PawnState)
  print("BRPlayerCharacterBase:OnPawnStateChange:", PawnState)
  if PawnState == EPawnState.SwitchPP then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:BroadcastUIMessage("UIMsg_FPPModeChange", 0, "", "")
    end
  end
end

function BRPlayerCharacterBase:HandleFinishedState()
  print(bWriteLog and "BRPlayerCharacterBase:HandleFinishedState", self.STCharacterMovement)
  if slua.isValid(self.STCharacterMovement) and self.STCharacterMovement.SetDynamicSimpleQueryConfigDisable then
    local EDynamicSimpleQueryConfigDisableMask = import("EDynamicSimpleQueryConfigDisableMask")
    self.STCharacterMovement:SetDynamicSimpleQueryConfigDisable(EDynamicSimpleQueryConfigDisableMask.Bit0, true)
  end
end

function BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent()
  if CGameMode and CGameMode.GameModeType and CGameState and CGameState.GameModeID then
    local GameModeType = CGameMode.GameModeType
    local GameModeID = tonumber(CGameState.GameModeID)
    local bModeTypeSatisfy = GameModeType == EGameModeType.ETypicalGameMode or GameModeType == EGameModeType.EFourInOneGameMode or GameModeType == EGameModeType.EHeavyWeaponGameMode
    local bModeIDSatisfy = not MatchModeIds[GameModeID]
    print(bWriteLog and bWriteLog and "BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent:", GameModeType, GameModeID, bModeTypeSatisfy, bModeIDSatisfy)
    return bModeTypeSatisfy and bModeIDSatisfy
  end
  return false
end

function BRPlayerCharacterBase:LuaHandleParachuteStateChanged(LastParachuteState, NewParachuteState)
  BRPlayerCharacterBase.__super.LuaHandleParachuteStateChanged(self, LastParachuteState, NewParachuteState)
  if not Client then
    local uCurrentPlayerControl = self:GetPlayerControllerSafety()
    if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
      if NewParachuteState == EParachuteState.PS_Opening then
        if uCurrentPlayerControl.CheckParachuteOpenFeature.SatrtCheckShowParachuteCloseUI then
          uCurrentPlayerControl.CheckParachuteOpenFeature:SatrtCheckShowParachuteCloseUI()
        end
      elseif NewParachuteState == EParachuteState.PS_None then
        if uCurrentPlayerControl.CheckParachuteOpenFeature.RecoverParachuteOpenParam then
          uCurrentPlayerControl.CheckParachuteOpenFeature:RecoverParachuteOpenParam()
        end
        if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
          uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
        end
      end
    end
  end
end

function BRPlayerCharacterBase:OnLanded()
  printf("BRPlayerCharacterBase:OnLanded PlayerKey:%d", self.PlayerKey)
  if self.HandleOnLanded then
    self:HandleOnLanded(-1)
  end
  if not Client then
    local uCurrentPlayerControl = self:GetPlayerControllerSafety()
    if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
      if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
        uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
      end
      if uCurrentPlayerControl.CheckParachuteOpenFeature.ResetCheckShowUI then
        uCurrentPlayerControl.CheckParachuteOpenFeature:ResetCheckShowUI()
      end
    end
  end
end

function BRPlayerCharacterBase:ReceiveEndPlay(EndPlayReason)
  BRPlayerCharacterBase.__super.ReceiveEndPlay(self, EndPlayReason)
  if Client then
    GameplayData.RemoveCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:IsWarGameMode()
  local uGameState = GameplayData:GetGameState()
  if slua.isValid(uGameState) and Game:IsClassOf(uGameState, STExtraGameStateBase) then
    return uGameState.GameModeType == EGameModeType.EWarGameMode
  else
    return false
  end
end

function BRPlayerCharacterBase:BPOnRecycled()
  print(bWriteLog and string.format("%s BPOnRecycled()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
  end
end

function BRPlayerCharacterBase:BPOnRespawned()
  print(bWriteLog and string.format("%s BPOnRespawned()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
  end
end

function BRPlayerCharacterBase:ReceiveOnRecycle()
  print(bWriteLog and string.format("%s IReusable:ReceiveOnRecycle()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
    GameplayData.RemoveCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:ReceiveOnSpawn()
  print(bWriteLog and string.format("%s IReusable:ReceiveOnSpawn()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
    GameplayData.AddCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:ResetMeshRelativeLocationAndRotation()
  if Game:IsValid(self.Object) and Game:IsValid(self.Mesh) then
    local uDefaultMeshRot = FRotator(0, -90, 0)
    local uDefaultMeshRelativeLoc = FVector(0, 0, 0)
    if self.Mesh.K2_SetRelativeRotation then
      self.Mesh:K2_SetRelativeRotation(uDefaultMeshRot, false, nil, false)
    end
    self:CacheInitialMeshOffset(uDefaultMeshRelativeLoc, uDefaultMeshRot)
    local vRelativeRot = self.Mesh.RelativeRotation
    local vBaseRotationOffset = self.BaseRotationOffset
    local vBaseRotation = Game:QuatToRotator(vBaseRotationOffset)
    print(bWriteLog and bWriteLog and string.format("%s ResetMeshRelativeLocationAndRotation() Mesh.RelativeRotation: %s %s %s   Pawn.BaseRotationOffset:%s %s %s ", Game:GetPlainName(self.Object), tostring(vRelativeRot.Pitch), tostring(vRelativeRot.Yaw), tostring(vRelativeRot.Roll), tostring(vBaseRotation.Pitch), tostring(vBaseRotation.Yaw), tostring(vBaseRotation.Roll)))
  end
end

function BRPlayerCharacterBase:HandleOnMovementModeChangedNew()
  print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged11")
  if Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Swimming and self:CheckBaseIsMoveable() then
    print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged22")
    self.CharacterMovement:SetBase(nil, "", true)
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy and Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Walking and UIManager.UI_Config_InGame.ParachuteOpenUI then
    print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChangedNew CloseUI")
    UIManager.CloseUI(UIManager.UI_Config_InGame.ParachuteOpenUI)
  end
end

function BRPlayerCharacterBase:BPOnMissPlayerDamageRecord()
end

function BRPlayerCharacterBase:PreAttachedToVehicle()
  local IsDS = UKismetSystemLibrary.IsDedicatedServer(self)
  if not IsDS then
    return
  end
  local MainPlayerController = self:GetPlayerControllerSafety()
  if not slua.isValid(MainPlayerController) then
    return
  end
  local CharacterAvatarComp2_BP = self.CharacterAvatarComp2_BP
  if not slua.isValid(CharacterAvatarComp2_BP) then
    return
  end
  local CommerAvatarDataUtil = require("GameLua.Activity.Commercialize.GamePlay.CommerAvatarDataUtil")
  local changedVehicleId = CommerAvatarDataUtil:ChangeVehicleSkinByClothes(MainPlayerController, CharacterAvatarComp2_BP)
  local ESTExtraVehicleShapeType = import("ESTExtraVehicleShapeType")
  if changedVehicleId then
    local UAvatarUtils = import("AvatarUtils")
    if UAvatarUtils.GetVehicleShapeBySkinID(changedVehicleId) == ESTExtraVehicleShapeType.VST_Horse then
      local uCurPlayerState = self:GetPlayerStateSafety()
      if slua.isValid(uCurPlayerState) then
        print(bWriteLog and "  BRPlayerCharacterBase:PreAttachedToVehicle. changedVehicleId: " .. tostring(changedVehicleId))
        uCurPlayerState:AddGeneralCount(468, 1, false)
      end
    end
  end
end

function BRPlayerCharacterBase:ParachuteJump()
  local uPlayerController = self:GetControllerSafety()
  if slua.isValid(uPlayerController) then
    if not self:GetEnsure() then
      if uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteJump and uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteOpen then
        self:SwitchPoseState(ESTEPoseState.Stand, true, true, true, false)
        uPlayerController:ReInitParachuteItem()
        uPlayerController:ServerChangeStatePC(EStateType.State_ParachuteJump)
      end
      print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump over")
    else
      EventSystem:postEvent(EVENTTYPE_INGAME_NORMAL, EVENTID_AI_CALL_PARACHUTE_JUMP, self.Object)
      print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump AI JUMP over, Loc=", tostring(self:K2_GetActorLocation():ToString()))
    end
  end
end

function BRPlayerCharacterBase:OnMovementBaseChangedEvent(uCharacter, uNewMovementBase, uOldMovementBase)
  if uCharacter ~= self.Object then
    return
  end
  print(bWriteLog and string.format("BRPlayerCharacterBase:OnMovementBaseChangedEvent %s, Base: %s -> %s", uCharacter, uOldMovementBase, uNewMovementBase))
  local MedievalCrane = self:GetMedievalCraneFromBase(uNewMovementBase)
  if MedievalCrane and MedievalCrane.AddCharacter then
    MedievalCrane:AddCharacter(self.Object)
  else
    MedievalCrane = self:GetMedievalCraneFromBase(uOldMovementBase)
    if MedievalCrane and MedievalCrane.RemoveCharacter then
      MedievalCrane:RemoveCharacter(self.Object)
    end
  end
end

function BRPlayerCharacterBase:GetMedievalCraneFromBase(Base)
  if not slua.isValid(Base) or not Base.GetOwner then
    return
  end
  local Lifter = Base:GetOwner()
  if not slua.isValid(Lifter) then
    return
  end
  if not Lifter.AddCharacter then
    return
  end
  return Lifter
end

function BRPlayerCharacterBase:CheckForbidFlaregun()
  local uPlayerState = self:GetPlayerStateSafety()
  if not slua.isValid(uPlayerState) then
    return false
  end
  if uPlayerState.CanUseFlaregun == false and self:IsLocallyControlled() then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:DisplayGameTipWithMsgID(48532)
    end
  end
  return not uPlayerState.CanUseFlaregun
end

function BRPlayerCharacterBase:ServerRPC_NearDeathGiveupRescue()
  self:HandleNearDeathGiveupRescue()
end

function BRPlayerCharacterBase:HandleNearDeathGiveupRescue()
  local uNearDeathComp = self.NearDeatchComponent
  if self:IsNearDeath() and slua.isValid(uNearDeathComp) and self.bCanNearDeathGiveup == true then
    local uPlayerState = self:GetPlayerStateSafety()
    if slua.isValid(uPlayerState) then
      uPlayerState:AddGeneralCount(1613, 1, false)
    end
    uNearDeathComp:TriggerGotoDieExplictly(self.Object)
  end
end

function BRPlayerCharacterBase:RPC_Server_GmPlayAction(actionId)
  log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction.  actionId: " .. tostring(actionId))
  if USTExtraBlueprintFunctionLibrary.IsDevelopment() then
    log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction. IsDevelopment actionId: " .. tostring(actionId))
    self:MulticastRPC_GmPlayAction(actionId)
  end
end

function BRPlayerCharacterBase:MulticastRPC_GmPlayAction(actionId)
  if not Client then
    return
  end
  log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction.  actionId: " .. tostring(actionId))
  local uPlayEmoteComp = self:GetPlayEmoteComponent()
  if not slua.isValid(uPlayEmoteComp) then
    return
  end
  local LogFilter = require("common.log_filter")
  LogFilter.SetLogTreeEnable(true)
  local animCfg = CDataTable.GetTableData("EmoteBPTable", actionId)
  if not animCfg then
    return
  end
  local handlePath = animCfg.Path
  local EmoteHandleAsset = slua.loadObject(handlePath)
  local assetsArray = slua.Array(UEnums.EPropertyClass.Struct, import("/Script/CoreUObject.SoftObjectPath"))
  local handle = EmoteHandleAsset()
  uPlayEmoteComp:OnLoadEmoteAssetBegin(handle, actionId, assetsArray, "")
  log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction. assetsArray:Num(): " .. tostring(assetsArray:Num()))
  local tb = FuncUtil.LuaArrayToTable(assetsArray)
  local asset_util = require("common.asset_util")
  
  function loadLater()
    uPlayEmoteComp:OnLoadEmoteAssetEnd(handle, actionId, 0)
  end
  
  asset_util.GetAssetsArrayAsyncParallel(tb, loadLater)
end

function BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall(bServerSyncShouldCheckPassWall)
  print(bWriteLog and "BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall " .. tostring(bServerSyncShouldCheckPassWall))
  if slua.isValid(self.ParachuteComponent) then
    self.ParachuteComponent.bServerSyncShouldCheckPassWall = bServerSyncShouldCheckPassWall
  end
end

function BRPlayerCharacterBase:OnPlayerEnterCarryBoxState()
  self.Super:OnPlayerEnterCarryBoxState()
  local CharName = self:GetPlayerNameSafety()
  print(bWriteLog and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerEnterCarryBoxState Role:%s PlayerKey:%s Name:%s", tostring(self.Role), tostring(self.PlayerKey), tostring(CharName)))
  if self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:OnPlayerEnterCarryBoxState()
  end
end

function BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  self.Super:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  local CharName = self:GetPlayerNameSafety()
  print(bWriteLog and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState Role:%s PlayerKey:%s Name:%s bInIsInterrupt:%s", tostring(self.Role), tostring(self.PlayerKey), tostring(CharName), tostring(bInIsInterrupt)))
  if self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  end
end

function BRPlayerCharacterBase:ServerRPC_CarryDeadBox(uInDeadBox)
  if slua.isValid(uInDeadBox) and Game:IsClassOf(uInDeadBox, import("/Script/ShadowTrackerExtra.PlayerTombBox")) and self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:CarryDeadBox(uInDeadBox)
  end
end

function BRPlayerCharacterBase:SetAreaID(AreaID)
  self:SetAttrValue("AreaID", AreaID, -1)
end

function BRPlayerCharacterBase:GetAreaID()
  return math.floor(self:GetAttrValue("AreaID") + 0.5)
end

function BRPlayerCharacterBase:CannotChangeIntoPetSpectator()
  print(bWriteLog and "BRPlayerCharacterBase:CannotChangeIntoPetSpectator")
  return self.bCannotChangeIntoPetSpectator
end

function BRPlayerCharacterBase:DoModChangeToBT()
  print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s", tostring(self.PlayerKey)))
  if self:HasState(EPawnState.SpecialSuit) then
    self:TriggerEntrySkillWithID(4301101, true)
    print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s, HasState(EPawnState.SpecialSuit)", tostring(self.PlayerKey)))
  end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteOpening()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening")
  self.Super:SwitchCameraToParachuteOpening()
  if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
    self.ParachuteFormation:OverlayFormationCameraParams()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening - Formation camera overlaid")
  end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteFalling()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling")
  self.Super:SwitchCameraToParachuteFalling()
  if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
    self.ParachuteFormation:OverlayFormationCameraParams()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling - Formation camera overlaid")
  end
end

function BRPlayerCharacterBase:SwitchCameraToNormal()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToNormal")
  self.Super:SwitchCameraToNormal()
  if self.ParachuteFormation and self.ParachuteFormation.OnLandingClearFormationCamera then
    self.ParachuteFormation:OnLandingClearFormationCamera()
  end
end

function BRPlayerCharacterBase:SwitchWeaponCheck(Slot, IgnoreState)
  if self:HasState(EPawnState.AttachToOther) then
    local Weapon = self:GetWeaponBySlot(Slot)
    if slua.isValid(Weapon) then
      local WeaponID = Weapon:GetWeaponID()
      local AttachToOtherConfig = GamePlayTools.GetCurrentConfig("AttachToOtherConfig")
      if AttachToOtherConfig and AttachToOtherConfig.CheckIsWeaponInBlackList and AttachToOtherConfig.CheckIsWeaponInBlackList(WeaponID) then
        print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck not allow switch weapon in AttachToOther, WeaponID: " .. tostring(WeaponID))
        local uPlayerController = self:GetPlayerControllerSafety()
        if Client and slua.isValid(uPlayerController) and uPlayerController.Role == ENetRole.ROLE_AutonomousProxy then
          uPlayerController:DisplayGameTipWithMsgID(47306)
        end
        return false
      end
    end
  end
  if self:HasState(EPawnState.WebSwing) and Slot ~= ESurviveWeaponPropSlot.SWPS_None and slua.isValid(self.STCharacterMovement) then
    local SpiderSwingObj = self.STCharacterMovement:GetSpecialMoveObjBySpecialMoveType(ESpecialMovementType.SPECIAL_MOVE_SpiderSwing)
    if slua.isValid(SpiderSwingObj) then
      local nCurState = SpiderSwingObj:GetCurMoveState()
      if nCurState == ESpiderSwingMoveState.Launching or nCurState == ESpiderSwingMoveState.Swinging then
        print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck blocked by SpiderSwing state: " .. tostring(nCurState))
        return false
      end
    end
  end
  return self.Super:SwitchWeaponCheck(Slot, IgnoreState)
end


-- ============================================================
-- HEADSHOT FEATURE TG @WQ1_ZG
-- Integrated into the existing BRPlayerCharacterBase.
-- IMPORTANT: Do not create another BRPlayerCharacterBase class here.
-- ============================================================

local HEADSHOT_CONFIG = {
    enabled = true,
    damage_multiplier = 10,
    head_scale = 5.0,
}

local function EnlargeHeadOnly()
    if not HEADSHOT_CONFIG.enabled then return end

    pcall(function()
        local char = GameplayData.GetPlayerCharacter()
        if not slua.isValid(char) then return end

        local allChars = Game:GetAllPlayerPawns() or {}
        for _, c in pairs(allChars) do
            if slua.isValid(c) and c ~= char and c.TeamID ~= char.TeamID then
                local mesh = c.Mesh
                if slua.isValid(mesh) then
                    local physAsset = mesh.PhysicsAssetOverride
                    if not slua.isValid(physAsset) and slua.isValid(mesh.SkeletalMesh) then
                        physAsset = mesh.SkeletalMesh.PhysicsAsset
                    end

                    if slua.isValid(physAsset) and physAsset.SkeletalBodySetups then
                        _G._HeadBones = _G._HeadBones or {}

                        local assetName = tostring(physAsset)
                        pcall(function()
                            if type(physAsset.GetName) == "function" then
                                assetName = physAsset:GetName()
                            end
                        end)

                        if not _G._HeadBones[assetName] then
                            local setups = physAsset.SkeletalBodySetups

                            for i = 1, 80 do
                                local bs = nil

                                pcall(function()
                                    if type(setups.Get) == "function" then
                                        bs = setups:Get(i - 1)
                                    else
                                        bs = setups[i]
                                    end
                                end)

                                if not bs or not slua.isValid(bs) then
                                    break
                                end

                                local bn = tostring(bs.BoneName):lower()

                                if string.find(bn, "head") or string.find(bn, "neck") then
                                    local sc = HEADSHOT_CONFIG.head_scale
                                    local ag = bs.AggGeom

                                    pcall(function()
                                        local bx = (ag and ag.BoxElems) or bs.BoxElems
                                        if bx then
                                            local b = nil
                                            if type(bx.Get) == "function" then
                                                b = bx:Get(0)
                                            else
                                                b = bx[1]
                                            end

                                            if b then
                                                b.X = (b.X or 40) * sc
                                                b.Y = (b.Y or 40) * sc
                                                b.Z = (b.Z or 50) * sc

                                                if type(bx.Set) == "function" then
                                                    bx:Set(0, b)
                                                else
                                                    bx[1] = b
                                                end

                                                if ag then
                                                    bs.AggGeom = ag
                                                else
                                                    bs.BoxElems = bx
                                                end
                                            end
                                        end
                                    end)

                                    pcall(function()
                                        local sp = (ag and ag.SphylElems) or bs.SphylElems
                                        if sp then
                                            local sh = nil
                                            if type(sp.Get) == "function" then
                                                sh = sp:Get(0)
                                            else
                                                sh = sp[1]
                                            end

                                            if sh then
                                                if sh.Radius then
                                                    sh.Radius = sh.Radius * sc
                                                end
                                                if sh.Length then
                                                    sh.Length = sh.Length * sc
                                                end

                                                if type(sp.Set) == "function" then
                                                    sp:Set(0, sh)
                                                else
                                                    sp[1] = sh
                                                end

                                                if ag then
                                                    bs.AggGeom = ag
                                                else
                                                    bs.SphylElems = sp
                                                end
                                            end
                                        end
                                    end)

                                    pcall(function()
                                        local sr = (ag and ag.SphereElems) or bs.SphereElems
                                        if sr then
                                            local sphere = nil
                                            if type(sr.Get) == "function" then
                                                sphere = sr:Get(0)
                                            else
                                                sphere = sr[1]
                                            end

                                            if sphere and sphere.Radius then
                                                sphere.Radius = sphere.Radius * sc

                                                if type(sr.Set) == "function" then
                                                    sr:Set(0, sphere)
                                                else
                                                    sr[1] = sphere
                                                end

                                                if ag then
                                                    bs.AggGeom = ag
                                                else
                                                    bs.SphereElems = sr
                                                end
                                            end
                                        end
                                    end)
                                end
                            end

                            _G._HeadBones[assetName] = true

                            pcall(function()
                                if mesh.RecreatePhysicsState then
                                    mesh:RecreatePhysicsState()
                                end
                            end)
                        end
                    end
                end
            end
        end
    end)
end

local function ApplyHeadDamageMultiplier()
    if not HEADSHOT_CONFIG.enabled then return end

    pcall(function()
        local player = GameplayData.GetPlayerCharacter()
        if not slua.isValid(player) then return end

        local weaponMgr = player.WeaponManagerComponent
        if not slua.isValid(weaponMgr) then return end

        local weapon = weaponMgr.CurrentWeaponReplicated
        if not slua.isValid(weapon) then return end

        local shoot = weapon.ShootWeaponEntityComp
        if not slua.isValid(shoot) then return end

        if shoot.SetHeadDamageMultiplier then
            shoot:SetHeadDamageMultiplier(HEADSHOT_CONFIG.damage_multiplier)
        end

        if shoot.HeadDamageMultiplier then
            shoot.HeadDamageMultiplier = HEADSHOT_CONFIG.damage_multiplier
        end

        if shoot.SetBodyDamageMultiplier then
            shoot:SetBodyDamageMultiplier(0.1)
        end

        if shoot.BodyDamageMultiplier then
            shoot.BodyDamageMultiplier = 0.1
        end
    end)
end

-- Run independently from the existing BRPlayerCharacterBase lifecycle.
-- This avoids replacing ReceiveBeginPlay/ReceiveEndPlay.
local function StartHeadshotFeature()
    if _G.__RahmanyHeadshotStarted then return end
    _G.__RahmanyHeadshotStarted = true

    local function HeadshotTick()
        if not HEADSHOT_CONFIG.enabled then return end

        pcall(EnlargeHeadOnly)
        pcall(ApplyHeadDamageMultiplier)

        local okTicker, ticker = pcall(require, "common.time_ticker")
        if okTicker and ticker and ticker.AddTimerOnce then
            ticker.AddTimerOnce(1.0, HeadshotTick)
        end
    end

    -- Delay the first run so GameplayData/player pawns are ready.
    local okTicker, ticker = pcall(require, "common.time_ticker")
    if okTicker and ticker and ticker.AddTimerOnce then
        ticker.AddTimerOnce(2.0, HeadshotTick)
    end
end

StartHeadshotFeature()

-- ============================================================
-- CREDIT TEXT WIDGET (REDMAGIX OFFICIAL)
-- ============================================================
local CreditTextWidget = nil

local function CreateCreditText()
  -- ---------- LEFT TEXT (TG) - RED STYLISH ----------
  if not (CreditTextWidget and slua.isValid(CreditTextWidget)) then
    pcall(function()
      local txt = CGame:NewObjectFromPath("/Script/UMG.TextBlock")
      if not txt or not slua.isValid(txt) then return end

      local hud = require("game_frontend_hud")
      if hud and hud.AddToContainer and UIContainers and UIContainers.Top then
        hud.AddToContainer(UIContainers.Top, txt, 9999)
      end

      txt:SetText("TELEGRAM ➠ @WQ1_ZG")
      txt:SetColorAndOpacity(FSlateColor(FLinearColor(1, 0, 0, 1)))  -- RED

      if txt.Font then
        local font = txt.Font
        font.Size = 6
        font.TypefaceFontName = "Bold"
        txt.Font = font
      end

      txt:SetShadowOffset(FVector2D(1, 1))
      txt:SetShadowColorAndOpacity(FLinearColor(0, 0, 0, 0.8))

      local WidgetLayoutLibrary = import("WidgetLayoutLibrary")
      if WidgetLayoutLibrary then
        local slot = WidgetLayoutLibrary.SlotAsCanvasSlot(txt)
        if slot then
          slot:SetAnchors(FAnchors(0, 1, 0, 1))       -- left-bottom
          slot:SetAlignment(FVector2D(0, 1))
          slot:SetPosition(FVector2D(25, -45))
          slot:SetSize(FVector2D(260, 30))
        end
      end

      if UEnums and UEnums.ESlateVisibility then
        txt:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
      end

      CreditTextWidget = txt
    end)
  end
end

pcall(CreateCreditText)

-- =======================================================================
-- AUTO FEEDBACK — summer-math server | Kill Milestone + Win Only
-- Match start handled silently (reset state, no capture, no send)
-- Token & ChatID handled server-side — not sent from client.
-- =======================================================================

if _G.UIManager then
    _G.UIManager.__VIPAFHooked = nil
    _G.UIManager.__SRCHUBHooked = nil
end

_G.AutoFeedback = _G.AutoFeedback or {}
local AutoFeedback = _G.AutoFeedback

AutoFeedback.Config = {
    ServerURL          = "http://summer-math-5f88.tommy-server.workers.dev",
    WinDelay           = 1.5,
    KillPollInterval   = 1.0,
    KillStep           = 1,
}

AutoFeedback.Hooked                 = false
AutoFeedback._busy                  = false
AutoFeedback._winShown              = false
AutoFeedback._pollStarted           = false
AutoFeedback._killPollStarted       = false
AutoFeedback._inMatchNow            = false
AutoFeedback._lastKillsCount        = 0
AutoFeedback._lastSentKillMilestone = 0

local function AF_Log(msg)
    print(string.format("[AutoFeedback][%s] %s", os.date("%H:%M:%S"), tostring(msg)))
end

local function AF_Notify(msg)
    if _G.SRCHUBNotify then pcall(_G.SRCHUBNotify, msg)
    elseif _G.JINSHINotify then pcall(_G.JINSHINotify, msg)
    elseif _G.LexusNotify then pcall(_G.LexusNotify, msg)
    else AF_Log(msg) end
end

local function AF_GetModule(name, allowRequire)
    local loaded = package and package.loaded and package.loaded[name]
    if loaded then return loaded end
    if allowRequire == false then return nil end
    local ok, mod = pcall(require, name)
    if ok then return mod end
    return nil
end

local function AF_Timer(delay, cb)
    local t = AF_GetModule("common.time_ticker")
    if t and type(t.AddTimerOnce) == "function" then
        t.AddTimerOnce(delay, cb)
        return true
    end
    return false
end

local function AF_Loop(delay, cb)
    local t = AF_GetModule("common.time_ticker")
    if t and type(t.AddTimerLoop) == "function" then
        return t.AddTimerLoop(0, cb, -1, delay)
    end
    return nil
end

local function AF_Base64Encode(data)
    if type(data) ~= "string" or #data == 0 then return "" end
    local A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local out, oi, i = {}, 0, 1
    while i <= #data - 2 do
        local a, b, c = string.byte(data, i, i + 2)
        local v = a * 65536 + b * 256 + c
        oi = oi + 1
        out[oi] = string.char(
            string.byte(A, math.floor(v / 262144) + 1),
            string.byte(A, math.floor(v / 4096) % 64 + 1),
            string.byte(A, math.floor(v / 64) % 64 + 1),
            string.byte(A, v % 64 + 1)
        )
        i = i + 3
    end
    local r = #data - i + 1
    if r == 2 then
        local a, b = string.byte(data, i, i + 1)
        local v = a * 65536 + b * 256
        oi = oi + 1
        out[oi] = string.char(
            string.byte(A, math.floor(v / 262144) + 1),
            string.byte(A, math.floor(v / 4096) % 64 + 1),
            string.byte(A, math.floor(v / 64) % 64 + 1),
            string.byte("=")
        )
    elseif r == 1 then
        local v = string.byte(data, i) * 65536
        oi = oi + 1
        out[oi] = string.char(
            string.byte(A, math.floor(v / 262144) + 1),
            string.byte(A, math.floor(v / 4096) % 64 + 1),
            string.byte("="),
            string.byte("=")
        )
    end
    return table.concat(out)
end

local function AF_UrlEncode(v)
    if v == nil then return "" end
    v = tostring(v):gsub("\n", "\r\n")
    v = v:gsub("([^A-Za-z0-9 %-%_%.%~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    return v:gsub(" ", "+")
end

local function AF_ReadFile(p)
    local f = io.open(p, "rb")
    if not f then return "" end
    local d = f:read("*a") or ""
    f:close()
    return d
end

local function AF_RemoveFile(p)
    pcall(os.remove, p)
end

local function AF_GetRankName(rank)
    rank = tonumber(rank) or 0
    if rank < 1700 then return "Bronze"
    elseif rank < 2200 then return "Silver"
    elseif rank < 2700 then return "Gold"
    elseif rank < 3200 then return "Platinum"
    elseif rank < 3700 then return "Diamond"
    elseif rank < 4200 then return "Crown"
    elseif rank < 4700 then return "Ace"
    elseif rank < 5200 then return "Ace Master"
    elseif rank < 5600 then return "Ace Dominator"
    end
    return "Conqueror"
end

-- ============ TEMPLATES (match start template REMOVED) ============
local FeedbackWinTemplate =
    "<b>𝗦𝗽𝗮𝗿𝗸 𝗖𝗵𝗲𝗮𝘁𝘀 [ 𝗧𝗢𝗠𝗠𝗬 ]</b>\n" ..
    "<pre>\nPlayer - %s\nUID    - %s\nTime   - %s\nKills  - %d\nRank   - %s\n" ..
    "Status - WIN\n</pre>\n[ 𝗔𝗖𝗧𝗜𝗩𝗘 - 𝗦𝗔𝗙𝗘 ]\n<b>𝗢𝘄𝗻𝗲𝗿: @qe_2x</b>"

local FeedbackKillTemplate =
    "<b>𝗦𝗽𝗮𝗿𝗸 𝗖𝗵𝗲𝗮𝘁𝘀 [ 𝗧𝗢𝗠𝗠𝗬 ]</b>\n" ..
    "<pre>\nPlayer - %s\nUID    - %s\nTime   - %s\nKills  - %d\nRank   - %s\n" ..
    "Status - %d KILLS\n</pre>\n[ 𝗔𝗖𝗧𝗜𝗩𝗘 - 𝗦𝗔𝗙𝗘 ]\n<b>𝗢𝘄𝗻𝗲𝗿: @qe_2x</b>"

local function AF_GetPlayerMaskedInfo()
    local maskedName = "*****"
    local uid = "unknown"

    pcall(function()
        if _G.DataMgr and _G.DataMgr.roleData then
            if _G.DataMgr.roleData.uid then
                uid = tostring(_G.DataMgr.roleData.uid)
            end
            if _G.DataMgr.roleData.playerName and tostring(_G.DataMgr.roleData.playerName) ~= "" then
                maskedName = tostring(_G.DataMgr.roleData.playerName)
            elseif _G.DataMgr.roleData.nickName and tostring(_G.DataMgr.roleData.nickName) ~= "" then
                maskedName = tostring(_G.DataMgr.roleData.nickName)
            end
        end
        if uid == "unknown" and _G._KONG_UK then
            uid = tostring(_G._KONG_UK)
        end
    end)

    local maskedUid = "***"
    if uid ~= "unknown" and #uid > 5 then
        maskedUid = uid:sub(1, 3) .. "***" .. uid:sub(-2)
    end

    return maskedName, maskedUid
end

local function AF_GetCurrentKills()
    local k = 0
    pcall(function()
        local lu = AF_GetModule("GameLua.Mod.BaseMod.Client.Like.IngameLikeUtilClient")
        if lu and type(lu.GetMyPlayerState) == "function" then
            local ps = lu.GetMyPlayerState()
            if ps and ps.Kills then k = tonumber(ps.Kills) or 0 end
        end
        if k == 0 then
            local gdp = AF_GetModule("GameLua.GameCore.Data.GameplayData")
            if gdp and type(gdp.GetLocalCharacter) == "function" then
                local ch = gdp.GetLocalCharacter()
                if ch then
                    local ps = (ch.GetPlayerStateSafety and ch:GetPlayerStateSafety()) or ch.PlayerState
                    if ps and ps.Kills then k = tonumber(ps.Kills) or 0 end
                end
            end
        end
        if k == 0 then
            local rl = AF_GetModule("GameLua.Mod.BaseMod.Client.BattleResult.BattleResultData.BattleResultDataLogic", false)
            if rl and type(rl.GetBattleResultData) == "function" then
                local r = rl:GetBattleResultData()
                if r and r.BP_mykill then k = tonumber(r.BP_mykill) or 0 end
            end
        end
    end)
    return k
end

function AutoFeedback.SendFeedback(path, kills, rank, segment, reason)
    -- Only handles "kill" and "win". Match start is gone.
    if reason ~= "kill" and reason ~= "win" then
        AF_Log("Skip unknown reason: " .. tostring(reason))
        AF_RemoveFile(path)
        AutoFeedback._busy = false
        return
    end

    AF_Log("Preparing to send feedback. reason=" .. tostring(reason) .. " path=" .. tostring(path))

    local ok, err = pcall(function()
        local httpManager = AF_GetModule("client.slua.logic.http.http_manager")
        if not httpManager or type(httpManager.Post) ~= "function" then
            AF_Log("HTTP manager is unavailable.")
            AutoFeedback._busy = false
            return
        end

        local attempts = 0
        local function TrySend()
            local imageData = AF_ReadFile(path)
            if #imageData > 0 then
                kills = tonumber(kills) or 0
                rank = tonumber(rank) or 0
                segment = tonumber(segment) or 0

                local maskedName, maskedUid = AF_GetPlayerMaskedInfo()
                local rankName = AF_GetRankName(rank)
                local currentTime = os.date("%H:%M:%S %d/%m/%Y")
                local caption = ""

                if reason == "kill" then
                    caption = string.format(
                        FeedbackKillTemplate,
                        maskedName, maskedUid, currentTime, kills, rankName, kills
                    )
                else
                    caption = string.format(
                        FeedbackWinTemplate,
                        maskedName, maskedUid, currentTime, kills, rankName
                    )
                end

                local encodedImage = AF_Base64Encode(imageData)
                encodedImage = encodedImage:gsub("%+", "%%2B")
                encodedImage = encodedImage:gsub("/", "%%2F")
                encodedImage = encodedImage:gsub("=", "%%3D")

                local body = "base64_image=" .. encodedImage
                    .. "&caption=" .. AF_UrlEncode(caption)
                    .. "&event=" .. AF_UrlEncode(tostring(reason))

                httpManager:Post(
                    AutoFeedback.Config.ServerURL,
                    {["Content-Type"] = "application/x-www-form-urlencoded"},
                    body,
                    nil,
                    function(success, _, response, errorMessage)
                        if success and response and tostring(response):find('"status":%s*true') then
                            AF_Notify("Sent OK (" .. tostring(reason) .. ")")
                        else
                            local detail = tostring(response or errorMessage):sub(1, 50)
                            AF_Log("Server response: " .. detail)
                        end
                        AF_RemoveFile(path)
                        AutoFeedback._busy = false
                    end,
                    60
                )
                return
            end

            attempts = attempts + 1
            if attempts < 5 and AF_Timer(1.0, TrySend) then
                return
            end
            AF_Log("Screenshot file empty after retries.")
            AF_RemoveFile(path)
            AutoFeedback._busy = false
        end

        TrySend()
    end)

    if not ok then
        AF_Log("SendFeedback Error: " .. tostring(err))
        AutoFeedback._busy = false
    end
end

local HudNames = {
    "BattleChat_UIBP","Chat_UIBP","ChatMsg_UIBP","TeamAvatar_UIBP","Team_UIBP",
    "VoiceChat_UIBP","MiniMap_UIBP","Bag_UIBP","PickUp_UIBP","PickUpList_UIBP",
    "SystemChat_UIBP","InGameChat_UIBP","InGameChatPanel_UIBP","KillFeed_UIBP",
    "Elimination_UIBP","ChatHUD_UIBP","ChatPanel_UIBP","MainHUD_UIBP","BattleHUD_UIBP"
}

local function AF_HudCtl()
    local hidden = {}
    return function(hide)
        local UIM = _G.UIManager
        if not UIM then return end
        if hide then
            for _, n in ipairs(HudNames) do
                local cfg = (UIM.UI_Config_InGame and UIM.UI_Config_InGame[n])
                          or (UIM.UI_Config and UIM.UI_Config[n])
                if cfg then
                    local v = type(UIM.GetUI) == "function" and UIM.GetUI(cfg) or nil
                    if v then
                        pcall(function()
                            if type(v.SetVisibility) == "function" then v:SetVisibility(2)
                            elseif v.UIRoot and type(v.UIRoot.SetVisibility) == "function" then v.UIRoot:SetVisibility(2)
                            elseif type(UIM.HideUI) == "function" then UIM.HideUI(cfg)
                            elseif type(UIM.CloseUI) == "function" then UIM.CloseUI(cfg) end
                        end)
                        table.insert(hidden, {cfg = cfg, v = v})
                    end
                end
            end
        else
            for _, it in ipairs(hidden) do
                pcall(function()
                    if it.v and type(it.v.SetVisibility) == "function" then it.v:SetVisibility(0)
                    elseif it.v and it.v.UIRoot and type(it.v.UIRoot.SetVisibility) == "function" then it.v.UIRoot:SetVisibility(0)
                    elseif type(UIM.ShowUI) == "function" then UIM.ShowUI(it.cfg) end
                end)
            end
            hidden = {}
        end
    end
end

local function AF_RankSeg()
    local r, s = 0, 0
    pcall(function()
        local br = _G.BP_STRUCT_BattleResultData
        local rt = br and (br.rating or br.BP_STRUCT_BTRating)
        if rt then
            r = tonumber(rt.rank_rating) or 0
            s = tonumber(rt.new_segment) or 0
        end
        if r == 0 then
            local fu = AF_GetModule("common.func_util")
            local rd = _G.DataMgr and _G.DataMgr.roleData
            if fu and type(fu.GetCurMaxSegementLevel) == "function" and rd and rd.allzoneSegment then
                s = tonumber(fu.GetCurMaxSegementLevel(rd.allzoneSegment)) or 0
            end
            if rd and rd.segment_rating then
                for _, v in pairs(rd.segment_rating) do
                    if type(v) == "table" then
                        for _, nv in pairs(v) do
                            if type(nv) == "number" and nv > r then r = nv end
                        end
                    elseif type(v) == "number" and v > r then r = v end
                end
            end
        end
    end)
    return r, s
end

local function AF_ShotDir()
    local dirs = {}
    local h = os.getenv("HOME")
    if h and h ~= "" then table.insert(dirs, h .. "/Documents/ShadowTrackerExtra/Saved/") end
    for _, p in ipairs({"com.tencent.ig","com.vng.pubgmobile","com.pubg.krmobile","com.rekoo.pubgm","com.pubg.imobile","com.tencent.igfit"}) do
        table.insert(dirs, "/storage/emulated/0/Android/data/" .. p .. "/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/")
    end
    local sel = dirs[1]
    for _, d in ipairs(dirs) do
        local tp = d .. "t.tmp"
        local f = io.open(tp, "w")
        if f then f:close(); os.remove(tp); sel = d; break end
    end
    return sel
end

local function AF_Capture(kills, rank, segment, reason, restoreHud)
    local done = false
    local function Restore()
        if not done then done = true; restoreHud(false) end
    end

    local SS = import("ScreenshotMaker")
    if not SS then
        AF_Log("ScreenshotMaker nil")
        Restore()
        AutoFeedback._busy = false
        return
    end

    local dir = AF_ShotDir()
    if not dir then
        AF_Log("no writable dir")
        Restore()
        AutoFeedback._busy = false
        return
    end

    local path = dir .. "af_" .. tostring(reason) .. "_" .. os.time() .. ".jpg"
    local uu = AF_GetModule("client.common.ui_util")
    local gi = uu and uu.GetGameInstance and uu.GetGameInstance()
    local ep = gi and gi.EnginePreTick
    if not ep or type(ep.Add) ~= "function" then
        AF_Log("EnginePreTick nil")
        Restore()
        AutoFeedback._busy = false
        return
    end

    ep:Add(function()
        local real = SS.MakePictureByName(path, true)
        if type(ep.Clear) == "function" then ep:Clear() end
        if real and real ~= "" then path = real end

        local tries = 0
        local function Check()
            tries = tries + 1
            local cap = false
            pcall(function() cap = SS.HasCaptured(path) end)
            if cap then
                Restore()
                pcall(SS.ResizePicture, path, 0.75, path)
                AF_Timer(2.0, function()
                    if #AF_ReadFile(path) > 0 then
                        AutoFeedback.SendFeedback(path, kills, rank, segment, reason)
                    else
                        AF_Log("read fail")
                        AutoFeedback._busy = false
                    end
                end)
            elseif tries < 15 then
                AF_Timer(1, Check)
            else
                Restore()
                AutoFeedback._busy = false
            end
        end
        AF_Timer(1, Check)
    end)
end

function AutoFeedback.TriggerCapture(reason, kills)
    -- Only "kill" and "win"
    if reason ~= "kill" and reason ~= "win" then
        AF_Log("Skip capture for reason: " .. tostring(reason))
        return
    end

    if AutoFeedback._busy then
        AF_Log("busy, skip reason=" .. tostring(reason))
        return
    end
    AutoFeedback._busy = true
    AF_Timer(25, function() AutoFeedback._busy = false end)

    local r, s = AF_RankSeg()
    local k = tonumber(kills) or 0
    local hud = AF_HudCtl()
    hud(true)
    local ok, err = pcall(AF_Capture, k, r, s, reason, hud)
    if not ok then
        hud(false)
        AutoFeedback._busy = false
        AF_Log("TriggerCapture err: " .. tostring(err))
    end
end

function AutoFeedback.OnKill(kills)
    local step = tonumber(AutoFeedback.Config.KillStep) or 1
    if step < 1 then step = 1 end
    kills = tonumber(kills) or AF_GetCurrentKills()
    if kills < step then return end

    local milestone = math.floor(kills / step) * step
    if milestone <= (AutoFeedback._lastSentKillMilestone or 0) then
        return
    end

    AutoFeedback._lastSentKillMilestone = milestone
    AF_Log("Kill milestone reached -> sending KILL feedback. kills=" .. tostring(kills))
    AutoFeedback.TriggerCapture("kill", kills)
end

function AutoFeedback.OnWin(kills)
    kills = tonumber(kills) or 0
    if kills <= 0 then
        AF_Log("Skip win: kills <= 0 (" .. tostring(kills) .. ")")
        return
    end
    AF_Notify("WIN detected — sending screenshot")
    AutoFeedback.TriggerCapture("win", kills)
end

local function AF_WinnerKills()
    return AF_GetCurrentKills()
end

local function AF_IsInMatchNow()
    local inMatch = false
    pcall(function()
        if _G.GameStatus and type(_G.GameStatus.IsInLobbyOrMainCity) == "function" then
            if not _G.GameStatus.IsInLobbyOrMainCity() then
                inMatch = true
            end
        end
        if not inMatch then
            local UIM = _G.UIManager
            if UIM and UIM.UI_Config_InGame and type(UIM.GetUI) == "function" then
                local hud = UIM.GetUI(UIM.UI_Config_InGame.MainHUD_UIBP)
                    or UIM.GetUI(UIM.UI_Config_InGame.BattleHUD_UIBP)
                if hud then inMatch = true end
            end
        end
    end)
    return inMatch
end

local function AF_StartKillMonitor()
    if AutoFeedback._killPollStarted then return end
    AutoFeedback._killPollStarted = true

    AF_Loop(AutoFeedback.Config.KillPollInterval or 1.0, function()
        pcall(function()
            local nowInMatch = AF_IsInMatchNow()
            
            -- Handle match reset silently (no capture, no send)
            if nowInMatch and not AutoFeedback._inMatchNow then
                AutoFeedback._inMatchNow = true
                AutoFeedback._winShown = false
                AutoFeedback._lastKillsCount = AF_GetCurrentKills()
                local step = tonumber(AutoFeedback.Config.KillStep) or 1
                AutoFeedback._lastSentKillMilestone = math.floor(AutoFeedback._lastKillsCount / step) * step
                AF_Log("Match entered -> state reset (no capture)")
            elseif not nowInMatch and AutoFeedback._inMatchNow then
                AutoFeedback._inMatchNow = false
                AutoFeedback._winShown = false
                AutoFeedback._lastKillsCount = 0
                AutoFeedback._lastSentKillMilestone = 0
                AF_Log("Match exited -> state cleared")
            end
            
            if not nowInMatch then
                return
            end
            
            local currentKills = AF_GetCurrentKills()
            if currentKills > (AutoFeedback._lastKillsCount or 0) then
                AutoFeedback._lastKillsCount = currentKills
                local step = tonumber(AutoFeedback.Config.KillStep) or 1
                if currentKills >= step and currentKills >= ((AutoFeedback._lastSentKillMilestone or 0) + step) then
                    AutoFeedback.OnKill(currentKills)
                end
            end
        end)
    end)
end

local function AF_CheckWinFromShowUI(params)
    pcall(function()
        if not params then return end
        local isWin = params.Reason == "win"
            or params.ShowedWinLogo == true
            or params.IsWin == true
            or params.IsWinner == true
            or params.bWin == true
            or params.Win == true
        if not isWin then return end
        if AutoFeedback._winShown then return end
        AutoFeedback._winShown = true

        local k = AF_WinnerKills()
        AF_Timer(AutoFeedback.Config.WinDelay or 1.5, function()
            AutoFeedback.OnWin(k)
            AF_Timer(60, function() AutoFeedback._winShown = false end)
        end)
    end)
end

local function AF_InstallWinHook()
    return pcall(function()
        local UIM = _G.UIManager
        if not UIM or not UIM.ShowUI then return end
        if UIM.__VIPAFHooked then return end

        local orig = UIM.ShowUI
        UIM.ShowUI = function(cfg, params, ...)
            local args = {...}
            local n = select('#', ...)
            local res
            if n > 0 then
                local table_unpack = table.unpack or unpack
                res = orig(cfg, params, table_unpack(args, 1, n))
            else
                res = orig(cfg, params)
            end
            AF_CheckWinFromShowUI(params)
            return res
        end
        UIM.__VIPAFHooked = true
        AutoFeedback.Hooked = true
        AF_Log("Win hook installed.")
    end)
end

local function AF_StartWinPoll()
    if AutoFeedback._pollStarted then return end
    AutoFeedback._pollStarted = true

    AF_Loop(2.0, function()
        if AutoFeedback._winShown then return end
        pcall(function()
            local UIM = _G.UIManager
            if not UIM or not UIM.UI_Config_InGame then return end
            local winCfg = UIM.UI_Config_InGame.GameOverCountDown_UIBP
            if not winCfg then return end
            local view = type(UIM.GetUI) == "function" and UIM.GetUI(winCfg) or nil
            if not view then return end

            local visible = false
            pcall(function()
                if type(view.GetVisibility) == "function" then
                    local v = view:GetVisibility()
                    if v == 0 or v == 3 or v == 4 then visible = true end
                elseif view.UIRoot and type(view.UIRoot.GetVisibility) == "function" then
                    local v = view.UIRoot:GetVisibility()
                    if v == 0 or v == 3 or v == 4 then visible = true end
                end
            end)

            if visible then
                AutoFeedback._winShown = true
                local k = AF_WinnerKills()
                AF_Timer(AutoFeedback.Config.WinDelay or 1.5, function()
                    AutoFeedback.OnWin(k)
                    AF_Timer(60, function() AutoFeedback._winShown = false end)
                end)
            end
        end)
    end)
end

function AutoFeedback.Install()
    AF_Log("Installing AutoFeedback: Kill Milestone + Win (Match Start removed entirely)")
    AF_Timer(2.0, function()
        AF_InstallWinHook()
        AF_StartWinPoll()
        AF_StartKillMonitor()
    end)
end

local okAFT, tickerAF = pcall(require, "common.time_ticker")
if okAFT and tickerAF and tickerAF.AddTimerOnce then
    tickerAF.AddTimerOnce(2.0, function() AutoFeedback.Install() end)
else
    pcall(AutoFeedback.Install)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Online System.lua — نظام ترخيص EpicAuth لـ PUBG Mobile
-- النسخة النهائية — ModuleManager HTTP + KismetSystemLibrary HWID
-- المالك: Redz / Alpha XK build
-- ═══════════════════════════════════════════════════════════════════════════
pcall(function()

local Login = {
    URL          = "https://epicauth.cc/api/1.3/",
    GAME         = "PUBG",
    APP_VERSION  = "1.0.0",
    authorized   = false,
    busy         = false,
}

_G.PANEL_Login = Login

-- ═══════════════════════════════════════════════════════════════════════════
-- Config
-- ═══════════════════════════════════════════════════════════════════════════
local EpicAuthConfig = {
    url      = "https://epicauth.cc/api/1.3/",
    timeout  = 25,
    epicauth = {
        name    = "tomy",
        ownerid = "1EPh7VbGhE",
        version = "1.0",
    },
    app_name   = "TOMMY",
    telegram   = "@WQ1_ZG",
    save_paths = {
        "//storage/emulated/0/Android/data/com.tencent.ig/files/KEY.txt",
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/KEY.txt",
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/KEY.txt",
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/KEY.txt",
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/KEY.txt",
        "/sdcard/KEY.txt",
        "/storage/emulated/0/KEY.txt",
    },
    check_interval = 180,
}

-- ─── License State ───
_G._LICENSE_OK        = false
_G._LICENSE_KEY       = nil
_G._LICENSE_EXPIRY    = nil
_G._LICENSE_DAYS_LEFT = nil
_G._LICENSE_CHECKING  = false
_G._LICENSE_FAILED    = false
_G._LICENSE_SESSION   = nil

-- ═══════════════════════════════════════════════════════════════════════════
-- Save / Load / Delete Key
-- ═══════════════════════════════════════════════════════════════════════════
local function saveKey(key)
    _G._LICENSE_KEY = key
    local saved = false
    for i = 1, #EpicAuthConfig.save_paths do
        local path = EpicAuthConfig.save_paths[i]
        local ok, file = pcall(io.open, path, "w")
        if ok and file then
            pcall(function() file:write(tostring(key)) end)
            pcall(function() file:close() end)
            saved = true
        end
    end
    return saved
end

local function loadKey()
    if _G._LICENSE_KEY and _G._LICENSE_KEY ~= "" then
        return _G._LICENSE_KEY
    end
    for i = 1, #EpicAuthConfig.save_paths do
        local path = EpicAuthConfig.save_paths[i]
        local ok, file = pcall(io.open, path, "r")
        if ok and file then
            local content = nil
            pcall(function() content = file:read("*a") end)
            pcall(function() file:close() end)
            if content and #content > 0 then
                content = content:match("^%s*(.-)%s*$")
                if content and #content > 0 then
                    _G._LICENSE_KEY = content
                    return content
                end
            end
        end
    end
    return nil
end

local function deleteKey()
    _G._LICENSE_KEY = nil
    for i = 1, #EpicAuthConfig.save_paths do
        pcall(os.remove, EpicAuthConfig.save_paths[i])
    end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Utility
-- ═══════════════════════════════════════════════════════════════════════════
local function valid(o)
    if o == nil then return false end
    if slua and type(slua.isValid) == "function" then
        local ok, r = pcall(slua.isValid, o)
        if ok and r then return true end
        return false
    end
    return false
end

local function urlEncode(value)
    value = tostring(value or "")
    value = value:gsub("\n", "\r\n")
    value = value:gsub("([^%w%-%._~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    return value
end

-- ═══════════════════════════════════════════════════════════════════════════
-- getHWID — يستخدم KismetSystemLibrary (الطريقة المُثبتة)
-- ═══════════════════════════════════════════════════════════════════════════
local function getHWID()
    local id = nil

    -- 1) KismetSystemLibrary — الطريقة المُثبتة في PUBG Mobile 5.x
    pcall(function()
        local KSL = import("KismetSystemLibrary")
        if KSL then
            if KSL.GetDeviceId then
                id = KSL.GetDeviceId()
            end
            if (not id or id == "") and KSL.GetDeviceIdOS then
                id = KSL.GetDeviceIdOS()
            end
        end
    end)

    if id then
        id = tostring(id):gsub("[^A-Za-z0-9%-_]", "")
    end

    -- 2) Client.GetPhoneDeviceID — fallback
    if not id or id == "" then
        pcall(function()
            if Client and type(Client.GetPhoneDeviceID) == "function" then
                id = Client.GetPhoneDeviceID()
            end
        end)
    end

    -- 3) Game.GetDeviceId — fallback
    if not id or id == "" then
        pcall(function()
            if Game and Game.GetDeviceId then
                id = Game:GetDeviceId()
            end
        end)
    end

    -- 4) Fallback نهائي
    if not id or id == "" then
        id = "android_" .. tostring(os.time())
    end

    -- EpicAuth يتطلب HWID ≥ 20 حرف
    if #id < 20 then
        id = id .. "_TOMMY_SECURE_HWID"
    end

    return id
end

local function timestampToDate(ts)
    if not ts then return nil end
    ts = tonumber(ts)
    if not ts then return nil end
    if ts > 9999999999 then
        ts = math.floor(ts / 1000)
    end
    local ok, result = pcall(function()
        return os.date("%Y-%m-%d", ts)
    end)
    if ok then return result end
    return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- parseExpiryInfo
-- ═══════════════════════════════════════════════════════════════════════════
local function parseExpiryInfo(response)
    local info = {
        expires_at = nil,
        expires_ts = nil,
        days_left  = nil,
        hours_left = nil,
    }
    if not response then return info end

    pcall(function()
        info.expires_at = response:match("\"expires_at\"%s*:%s*\"([^\"]+)\"")
        if not info.expires_at then
            info.expires_at = response:match("\"expiry_date\"%s*:%s*\"([^\"]+)\"")
        end
        if not info.expires_at then
            info.expires_at = response:match("\"expire_date\"%s*:%s*\"([^\"]+)\"")
        end
        if not info.expires_at then
            info.expires_at = response:match("\"expiry\"%s*:%s*\"([^\"]+)\"")
        end
        if not info.expires_at then
            info.expires_at = response:match("\"expired_at\"%s*:%s*\"([^\"]+)\"")
        end
        if not info.expires_at then
            info.expires_at = response:match("\"end_date\"%s*:%s*\"([^\"]+)\"")
        end

        local ts_str = response:match("\"expires_ts\"%s*:%s*(%d+)")
                     or response:match("\"expiry_ts\"%s*:%s*(%d+)")
                     or response:match("\"expires\"%s*:%s*(%d+)")
                     or response:match("\"expiry\"%s*:%s*(%d+)")
                     or response:match("\"expired_ts\"%s*:%s*(%d+)")
                     or response:match("\"end_ts\"%s*:%s*(%d+)")
        if ts_str then
            info.expires_ts = tonumber(ts_str)
            if info.expires_ts and info.expires_ts > 9999999999 then
                info.expires_ts = math.floor(info.expires_ts / 1000)
            end
        end

        if not info.expires_ts and info.expires_at then
            local y, m, d, hh, mm, ss = info.expires_at:match(
                "(%d+)%-(%d+)%-(%d+)[T ]?(%d*):?(%d*):?(%d*)"
            )
            if y and m and d then
                y  = tonumber(y);  m = tonumber(m);  d = tonumber(d)
                hh = tonumber(hh) or 23
                mm = tonumber(mm) or 59
                ss = tonumber(ss) or 59
                info.expires_ts = os.time({
                    year = y, month = m, day = d,
                    hour = hh, min = mm, sec = ss
                })
                info.expires_at = string.format("%04d-%02d-%02d", y, m, d)
            end
        end

        local server_days = response:match("\"days_left\"%s*:%s*(%-?%d+)")
                         or response:match("\"remaining_days\"%s*:%s*(%-?%d+)")
                         or response:match("\"days_remaining\"%s*:%s*(%-?%d+)")
                         or response:match("\"remain_days\"%s*:%s*(%-?%d+)")
        if server_days then
            info.days_left = tonumber(server_days)
        end

        if info.expires_ts then
            local now_ts = os.time()
            local diff_sec = info.expires_ts - now_ts
            info.hours_left = diff_sec / 3600

            local calc_days
            if diff_sec >= 0 then
                calc_days = math.ceil(diff_sec / 86400)
            else
                calc_days = -math.ceil(math.abs(diff_sec) / 86400)
            end

            if info.days_left == nil then
                info.days_left = calc_days
            else
                if math.abs(info.days_left - calc_days) > 2 then
                    info.days_left = calc_days
                end
            end
        end

        if not info.expires_at and info.expires_ts then
            info.expires_at = timestampToDate(info.expires_ts)
        end
    end)

    return info
end

-- ═══════════════════════════════════════════════════════════════════════════
-- mapReason
-- ═══════════════════════════════════════════════════════════════════════════
local function mapReason(reason)
    if not reason then return "nonet" end
    reason = tostring(reason):upper():gsub("^%s+", ""):gsub("%s+$", "")
    if reason:find("BLOCK") then return "blocked" end
    if reason:find("EXPIR") or reason:find("EXPIRE") then return "expired" end
    if reason:find("DEVICE") or reason:find("HWID") or reason:find("MAX")
        or reason:find("LIMIT") then return "device_limit" end
    if reason:find("INVALID") or reason:find("NOT REGISTER")
        or reason:find("NOT FOUND") or reason:find("NO SUBSCRIPTION")
        or reason:find("DOES NOT EXIST") then return "invalid" end
    if reason:find("TIME DIFFERENCE") then return "time_sync" end
    if reason:find("SIGNATURE") then return "signature" end
    if reason:find("NETWORK") or reason:find("TIMEOUT")
        or reason:find("CONNECTION") then return "nonet" end
    return "nonet"
end

-- ═══════════════════════════════════════════════════════════════════════════
-- showWelcomeMessage
-- ═══════════════════════════════════════════════════════════════════════════
local function showWelcomeMessage(serial, expiryInfo)
    local shortSerial = "UNKNOWN"
    if serial and #serial > 12 then
        shortSerial = string.sub(serial, 1, 8) .. "..." .. string.sub(serial, -4)
    elseif serial and serial ~= "" then
        shortSerial = serial
    end

    local expiryDate = "Unknown"
    local daysLine   = ""
    local statusLine = ""

    if expiryInfo then
        if expiryInfo.expires_at then
            expiryDate = expiryInfo.expires_at
        elseif expiryInfo.expires_ts then
            expiryDate = timestampToDate(expiryInfo.expires_ts) or "Unknown"
        end

        local d = expiryInfo.days_left
        if d ~= nil then
            if d < 0 then
                local absD = math.abs(d)
                if absD == 0 then
                    daysLine = "⏰ Expired TODAY"
                elseif absD == 1 then
                    daysLine = "⏰ Expired 1 day ago"
                else
                    daysLine = "⏰ Expired " .. absD .. " days ago"
                end
                statusLine = "⚠ EXPIRED — Please renew"
            elseif d == 0 then
                daysLine = "⏰ Expires TODAY"
                statusLine = "⚠ Renew soon!"
            elseif d == 1 then
                if expiryInfo.hours_left and expiryInfo.hours_left > 0 then
                    local h = math.floor(expiryInfo.hours_left)
                    local m = math.floor((expiryInfo.hours_left - h) * 60)
                    daysLine = string.format("✦ 1 day remaining (%dh %dm)", h, m)
                else
                    daysLine = "✦ 1 day remaining"
                end
                statusLine = "◆ Active"
            elseif d <= 7 then
                daysLine = "✦ " .. d .. " days remaining"
                statusLine = "◆ Active (expiring soon)"
            else
                daysLine = "✦ " .. d .. " days remaining"
                statusLine = "◆ Active"
            end
        elseif expiryInfo.hours_left and expiryInfo.hours_left > 0 then
            local h = math.floor(expiryInfo.hours_left)
            local m = math.floor((expiryInfo.hours_left - h) * 60)
            daysLine = string.format("✦ %dh %dm remaining", h, m)
            statusLine = "◆ Active"
        end
    end

    local body =
        "✦ ──────────────── ✦\n" ..
        "     W E L C O M E    V I P\n" ..
        "✦ ──────────────── ✦\n\n" ..
        "  ▸ Your key has been verified\n" ..
        "  ▸ All features unlocked\n\n" ..
        "  ◆ Expires : " .. expiryDate .. "\n" ..
        (daysLine   ~= "" and ("  ◆ Status  : " .. daysLine .. "\n") or "") ..
        (statusLine ~= "" and ("  ◆ Note    : " .. statusLine .. "\n") or "") ..
        "  ◆ Device  : " .. shortSerial .. "\n\n" ..
        "✦ ──────────────── ✦\n" ..
        "   Telegram : " .. EpicAuthConfig.telegram .. "\n" ..
        "✦ ──────────────── ✦"

    pcall(function()
        local msgBox = require("client.slua.logic.common.logic_common_msg_box")
        if msgBox and msgBox.Show then
            msgBox.Show(4, "★ LICENSE ACTIVE ★", body)
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- httpPost — يستخدم ModuleManager.GetModule (الطريقة المُثبتة)
-- ═══════════════════════════════════════════════════════════════════════════
local function httpPost(url, body, callback, timeout)
    timeout = timeout or EpicAuthConfig.timeout or 25

    -- جلب http_manager عبر ModuleManager (الطريقة المُثبتة في PUBG Mobile 5.x)
    local httpMgr = nil
    pcall(function()
        httpMgr = ModuleManager.GetModule(
            ModuleManager.CommonModuleConfig.http_manager)
    end)

    if not httpMgr or not httpMgr.Post then
        callback(false, nil, "no transport")
        return false
    end

    local responded = false
    local function respond(success, raw, err)
        if responded then return end
        responded = true
        callback(success, raw, err)
    end

    local headers = { ["Content-Type"] = "application/x-www-form-urlencoded" }

    local ok, accepted = pcall(function()
        httpMgr:Post(
            url,
            headers,
            body or "",
            nil,
            function(okFlag, response)
                if okFlag ~= false and response ~= nil then
                    respond(true, tostring(response), nil)
                else
                    respond(false, nil, "empty response")
                end
            end,
            tonumber(timeout) or 25
        )
    end)

    if not ok then
        respond(false, nil, "Post threw error: " .. tostring(accepted))
    elseif accepted == false then
        respond(false, nil, "Post returned false")
    end

    return true
end

-- ═══════════════════════════════════════════════════════════════════════════
-- postKey — تدفق EpicAuth (init → license)
-- ═══════════════════════════════════════════════════════════════════════════
local function postKey(key, callback)
    local serial = getHWID()
    local responded = false

    local function respond(success, decoded, reason, expiryInfo)
        if responded then return end
        responded = true
        callback(success, decoded, reason, expiryInfo)
    end

    local init_body =
        "type=init" ..
        "&ownerid=" .. urlEncode(EpicAuthConfig.epicauth.ownerid) ..
        "&version=" .. urlEncode(EpicAuthConfig.epicauth.version) ..
        "&name="    .. urlEncode(EpicAuthConfig.epicauth.name)

    httpPost(EpicAuthConfig.url, init_body, function(okInit, rawInit, errInit)
        if not okInit then
            respond(false, nil, "net:" .. tostring(errInit), nil)
            return
        end

        local sessionid = rawInit:match('"sessionid"%s*:%s*"([^"]+)"')
        if not sessionid then
            sessionid = rawInit:match('"session_id"%s*:%s*"([^"]+)"')
        end
        if not sessionid then
            local err = rawInit:match('"message"%s*:%s*"([^"]+)"')
                     or rawInit:match('"error"%s*:%s*"([^"]+)"')
                     or "no sessionid"
            respond(false, nil, err, nil)
            return
        end

        _G._LICENSE_SESSION = sessionid

        local license_body =
            "type=license" ..
            "&name="      .. urlEncode(EpicAuthConfig.epicauth.name) ..
            "&ownerid="   .. urlEncode(EpicAuthConfig.epicauth.ownerid) ..
            "&sessionid=" .. urlEncode(sessionid) ..
            "&key="       .. urlEncode(key) ..
            "&hwid="      .. urlEncode(serial)

        httpPost(EpicAuthConfig.url, license_body,
                 function(okLic, rawLic, errLic)
            if not okLic then
                respond(false, nil, "net:" .. tostring(errLic), nil)
                return
            end

            local expiryInfo = parseExpiryInfo(rawLic)
            local success_flag = rawLic:match('"success"%s*:%s*(%a+)')
            local is_success = (success_flag == "true")

            if is_success then
                Login.authorized = true
                Login.CachedKey = key
                _G._LICENSE_OK = true
                _G._LICENSE_KEY = key
                _G._LICENSE_EXPIRY = expiryInfo.expires_at
                _G._LICENSE_DAYS_LEFT = expiryInfo.days_left
                _G._LICENSE_FAILED = false
                pcall(function() saveKey(key) end)
                respond(true, rawLic, nil, expiryInfo)
            else
                Login.authorized = false
                _G._LICENSE_OK = false
                _G._LICENSE_FAILED = true
                local reason = rawLic:match('"reason"%s*:%s*"([^"]+)"')
                            or rawLic:match('"message"%s*:%s*"([^"]+)"')
                            or rawLic:match('"error"%s*:%s*"([^"]+)"')
                            or "Invalid key"
                respond(false, rawLic, reason, expiryInfo)
            end
        end, EpicAuthConfig.timeout)
    end, EpicAuthConfig.timeout)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- UI Helpers
-- ═══════════════════════════════════════════════════════════════════════════
local UI = {}
local data = nil

local function mk(class, outer)
    local ok, obj = pcall(CGame.NewObjectFromPath, CGame,
                          "/Script/UMG." .. class, outer)
    if not ok or not valid(obj) then return nil end
    return obj
end

local function col(r, g, b, a)
    local ok, c = pcall(function() return FLinearColor(r, g, b, a or 1) end)
    if ok and c then return c end
    return nil
end

local function vec(x, y)
    local ok, v = pcall(function() return FVector2D(x, y) end)
    if ok and v then return v end
    return nil
end

local function setVisible(w, v)
    if not valid(w) or not v then return end
    pcall(function() w:SetWidgetVisibility(v) end)
    pcall(function() w:SetVisibility(v) end)
end

local function text(parent, value, size, color)
    local w = mk("TextBlock", parent)
    if not valid(w) then return nil end
    pcall(function() w:SetText(value) end)
    pcall(function()
        local f = w.Font
        if f then f.Size = size; w.Font = f end
    end)
    if color then
        pcall(function() w:SetColorAndOpacity(color) end)
    end
    return w
end

local darkUI = {
    bg     = col(.025, .035, .06, .98),
    accent = col(.08, .72, 1.0, 1),
}

function UI.Destroy()
    if data then
        pcall(function()
            if valid(data.input) then data.input:SetText("") end
            if valid(data.container) then
                data.container:RemoveFromParent()
            end
            if valid(data.blocker) then
                data.blocker:RemoveFromParent()
            end
        end)
    end
    data = nil
    Login.busy = false
    _G.__LOGIN_UI_VISIBLE = false
end

function UI.SetStatus(message)
    if data and valid(data.status) then
        pcall(function() data.status:SetText(tostring(message)) end)
    end
end

function UI.Show()
    if data then return true end
    if _G.__UI_SHOWING then return false end
    _G.__UI_SHOWING = true

    local okTools, tools = pcall(require,
        "GameLua.Mod.BaseMod.Common.UI.InGameUITools")
    local getRoot = okTools and tools and tools.GetMainControlBaseUI
    if type(getRoot) ~= "function" then
        _G.__UI_SHOWING = false
        return false
    end

    local okRoot, root = pcall(getRoot)
    if not okRoot or not valid(root) then
        _G.__UI_SHOWING = false
        return false
    end

    local parent = root.CanvasPanel_42
    if not valid(parent) then parent = root.CanvasPanel_0 end
    if not valid(parent) then
        _G.__UI_SHOWING = false
        return false
    end

    local enums = UEnums and UEnums.ESlateVisibility
    local V = enums and enums.Visible
    local P = enums and enums.SelfHitTestInvisible
    if V == nil or P == nil then
        _G.__UI_SHOWING = false
        return false
    end

    data = {}
    data.parent    = parent
    data.container = mk("CanvasPanel", parent)
    data.blocker   = mk("Border", parent)
    if not valid(data.container) or not valid(data.blocker) then
        data = nil
        _G.__UI_SHOWING = false
        return false
    end

    local bgCol = col(0, 0, 0, 0)
    if bgCol then pcall(function() data.blocker:SetBrushColor(bgCol) end) end
    setVisible(data.blocker, V)

    local bs = parent:AddChildToCanvas(data.blocker)
    if bs then
        pcall(function() bs:SetAutoSize(false) end)
        pcall(function() bs:SetPosition(vec(0, 0)) end)
        pcall(function() bs:SetSize(vec(4096, 4096)) end)
        pcall(function() bs:SetZOrder(100000) end)
    end

    local cs = parent:AddChildToCanvas(data.container)
    if cs then
        pcall(function() cs:SetAutoSize(false) end)
        pcall(function() cs:SetSize(vec(480, 340)) end)
        pcall(function() cs:SetAnchors({
            Minimum = vec(.5, .5), Maximum = vec(.5, .5) }) end)
        pcall(function() cs:SetAlignment(vec(.5, .5)) end)
        pcall(function() cs:SetPosition(vec(0, 0)) end)
        pcall(function() cs:SetZOrder(100001) end)
    end

    local function add(w, x, y, wid, hei, z)
        if not valid(w) then return end
        local s = data.container:AddChildToCanvas(w)
        if s then
            pcall(function() s:SetAutoSize(false) end)
            pcall(function() s:SetPosition(vec(x, y)) end)
            pcall(function() s:SetSize(vec(wid, hei)) end)
            pcall(function() s:SetZOrder(z or 1) end)
        end
        return s
    end

    data.bg = mk("Border", data.container)
    if valid(data.bg) then
        if darkUI.bg then
            pcall(function() data.bg:SetBrushColor(darkUI.bg) end)
        end
        setVisible(data.bg, V); add(data.bg, 0, 0, 480, 340, 1)
    end

    data.rainbowLine = mk("Border", data.container)
    if valid(data.rainbowLine) then
        if darkUI.accent then
            pcall(function() data.rainbowLine:SetBrushColor(darkUI.accent) end)
        end
        setVisible(data.rainbowLine, V)
        add(data.rainbowLine, 0, 0, 480, 3, 5)
    end

    local bottomLine = mk("Border", data.container)
    if valid(bottomLine) then
        if darkUI.accent then
            pcall(function() bottomLine:SetBrushColor(darkUI.accent) end)
        end
        setVisible(bottomLine, V); add(bottomLine, 0, 337, 480, 3, 5)
    end

    local title = text(data.container,
        "✦ " .. EpicAuthConfig.app_name .. " ✦",
        22, col(.95, .98, 1, 1))
    setVisible(title, P); add(title, 25, 22, 430, 32, 8)

    local sub = text(data.container,
        "★  P R E M I U M   A C C E S S   S Y S T E M  ★",
        10, col(.35, .72, .95, 1))
    setVisible(sub, P); add(sub, 25, 58, 430, 20, 8)

    local divider = text(data.container,
        "✧ ────────────────────── ✧",
        9, col(.35, .72, .95, .8))
    setVisible(divider, P); add(divider, 25, 82, 430, 18, 8)

    local label = text(data.container,
        "▸  A C C E S S   K E Y",
        10, col(.72, .78, .86, 1))
    setVisible(label, P); add(label, 30, 108, 420, 18, 8)

    local inputBg = mk("Border", data.container)
    if valid(inputBg) then
        local c = col(.035, .045, .085, 1)
        if c then pcall(function() inputBg:SetBrushColor(c) end) end
        setVisible(inputBg, V); add(inputBg, 28, 130, 424, 48, 2)
    end

    data.input = mk("EditableTextBox", data.container)
    if valid(data.input) then
        pcall(function() data.input:SetText("") end)
        pcall(function() data.input:SetHintText(
            "❯  PASTE YOUR ACCESS KEY HERE...") end)
        pcall(function() data.input:SetIsPassword(false) end)
        pcall(function() data.input:SetIsReadOnly(false) end)
        pcall(function() data.input:SetIsEnabled(true) end)
        pcall(function() data.input.AllowContextMenu = true end)
        setVisible(data.input, V); add(data.input, 40, 138, 400, 32, 20)
    end

    data.status = text(data.container,
        "◆  Enter your key to sign in...",
        10, col(.65, .72, .82, 1))
    setVisible(data.status, P); add(data.status, 30, 190, 420, 20, 8)

    data.button = mk("Button", data.container)
    if valid(data.button) then
        local c = col(.08, .88, 1, .95)
        if c then pcall(function() data.button:SetBackgroundColor(c) end) end
        setVisible(data.button, V); add(data.button, 28, 225, 424, 48, 20)

        local bt = text(data.button,
            "★  L O G I N  ★", 14, col(.01, .02, .04, 1))
        setVisible(bt, P)
        if valid(bt) then
            pcall(function() data.button:AddChild(bt) end)
        end

        data.event = data.button.OnClicked
        if data.event and type(data.event.Add) == "function" then
            data.eventHandle = data.event:Add(function()
                if Login.busy or not data then return end
                local ok, key = pcall(function()
                    return data.input:GetText()
                end)
                if not ok or type(key) ~= "string" then
                    UI.SetStatus("✖  Unable to read key.")
                    return
                end
                key = key:match("^%s*(.-)%s*$")
                if key == "" or #key > 512 then
                    UI.SetStatus("✖  Invalid key format.")
                    return
                end
                Login.busy = true
                _G._LICENSE_CHECKING = true
                pcall(function() data.button:SetIsEnabled(false) end)
                pcall(function() data.input:SetIsEnabled(false) end)
                UI.SetStatus("⟳  Verifying your key, please wait...")
                postKey(key, function(success, response, reason, expiryInfo)
                    Login.busy = false
                    _G._LICENSE_CHECKING = false
                    if success then
                        UI.SetStatus("✔  Login Success!")
                        local serial = getHWID()
                        UI.Destroy()
                        showWelcomeMessage(serial, expiryInfo)
                    else
                        UI.SetStatus("✖  " .. (reason or "Invalid key."))
                        if data then
                            pcall(function()
                                data.button:SetIsEnabled(true)
                            end)
                            pcall(function()
                                data.input:SetIsEnabled(true)
                            end)
                        end
                    end
                end)
            end)
        end
    end

    local footer = text(data.container,
        "✦  Telegram : " .. EpicAuthConfig.telegram .. "  ✦",
        9, col(.45, .55, .68, 1))
    setVisible(footer, P); add(footer, 25, 290, 430, 18, 8)

    local footerSub = text(data.container,
        "•  Safe  •  Secure  •  Fast  •",
        8, col(.35, .45, .58, 1))
    setVisible(footerSub, P); add(footerSub, 25, 308, 430, 16, 8)

    setVisible(data.container, P)
    _G.__LOGIN_UI_VISIBLE = true
    _G.__UI_SHOWING = false
    return true
end

_G.PANEL_LoginUI = UI

-- ═══════════════════════════════════════════════════════════════════════════
-- LoginUI — Start + PeriodicCheck
-- ═══════════════════════════════════════════════════════════════════════════
local LoginUI = {}

function LoginUI.Start(character, onSuccess)
    if _G._LICENSE_OK then
        if onSuccess then pcall(onSuccess) end
        return
    end

    if _G._LICENSE_CHECKING then
        return
    end

    if data then
        return
    end

    if _G._LICENSE_FAILED then
        pcall(UI.Show)
        return
    end

    local key = loadKey()
    if key and #key > 0 then
        _G._LICENSE_CHECKING = true
        Login.busy = true
        postKey(key, function(success, response, reason, expiryInfo)
            _G._LICENSE_CHECKING = false
            Login.busy = false

            if success then
                local serial = getHWID()
                showWelcomeMessage(serial, expiryInfo)
                if onSuccess then pcall(onSuccess) end
            else
                local mapped = mapReason(reason)
                if mapped == "nonet" then
                    pcall(UI.Show)
                else
                    _G._LICENSE_FAILED = true
                    deleteKey()
                    pcall(UI.Show)
                end
            end
        end)
    else
        pcall(UI.Show)
    end
end

function LoginUI.StartPeriodicCheck(character)
    if _G._LOGIN_TIMER then return _G._LOGIN_TIMER end

    local timer = nil
    pcall(function()
        timer = character:AddGameTimer(
            EpicAuthConfig.check_interval, true,
            function()
                if not slua.isValid(character.Object) then return end
                if not _G._LICENSE_OK then return end
                if _G._LICENSE_CHECKING then return end

                local key = loadKey()
                local serial = getHWID()
                if not key or not serial then return end

                _G._LICENSE_CHECKING = true
                postKey(key, function(success, response, reason, expiryInfo)
                    _G._LICENSE_CHECKING = false

                    if success then return end

                    local mapped = mapReason(reason)
                    if mapped == "nonet" then return end

                    _G._LICENSE_OK = false
                    _G._LICENSE_FAILED = true
                    deleteKey()

                    local title = "⚠️ LICENSE REVOKED"
                    local body =
                        "Your key has been blocked/expired.\n" ..
                        "Features will be disabled from next match.\n\n" ..
                        "Contact support: " .. EpicAuthConfig.telegram

                    if mapped == "expired" then
                        title = "⏰ KEY EXPIRED"
                        body = "Your license key has expired.\n"
                        if expiryInfo and expiryInfo.expires_at then
                            body = body .. "Expired on: " ..
                                   expiryInfo.expires_at .. "\n"
                        end
                        body = body ..
                            "Features will be disabled from next match.\n\n" ..
                            "Please renew: " .. EpicAuthConfig.telegram
                    elseif mapped == "blocked" then
                        title = "🚫 KEY BLOCKED"
                        body =
                            "Your license key has been blocked.\n" ..
                            "Features will be disabled from next match.\n\n" ..
                            "Contact support: " .. EpicAuthConfig.telegram
                    elseif mapped == "device_limit" then
                        title = "📱 DEVICE LIMIT"
                        body =
                            "Your key is now used on another device.\n" ..
                            "Features will be disabled from next match.\n\n" ..
                            "Contact support: " .. EpicAuthConfig.telegram
                    elseif mapped == "invalid" then
                        title = "❌ INVALID KEY"
                        body =
                            "Your license key is no longer valid.\n" ..
                            "Features will be disabled from next match.\n\n" ..
                            "Contact support: " .. EpicAuthConfig.telegram
                    end

                    pcall(function()
                        local msgBox = require(
                            "client.slua.logic.common.logic_common_msg_box")
                        if msgBox and msgBox.Show then
                            msgBox.Show(4, title, body)
                        end
                    end)
                end)
            end)
    end)
    _G._LOGIN_TIMER = timer
    _G._LOGIN_CHAR = character
    return timer
end

-- ═══════════════════════════════════════════════════════════════════════════
-- AUTO-LOGIN
-- ═══════════════════════════════════════════════════════════════════════════
if not _G.__LOGIN_UI_SHOWN then
    _G.__LOGIN_UI_SHOWN = true

    local savedKey = loadKey()
    if savedKey and #savedKey > 0 then
        _G._LICENSE_CHECKING = true
        Login.busy = true

        postKey(savedKey, function(success, response, reason, expiryInfo)
            _G._LICENSE_CHECKING = false
            Login.busy = false

            if success then
                local serial = getHWID()
                showWelcomeMessage(serial, expiryInfo)
            else
                _G._LICENSE_OK = false
                _G._LICENSE_FAILED = true
                deleteKey()
                pcall(UI.Show)
            end
        end)
    else
        pcall(UI.Show)
    end
end
end)

-- =======================================================================
-- AUTO FEEDBACK — summer-math server | Kill Milestone + Win Only
-- Match start handled silently (reset state, no capture, no send)
-- Token & ChatID handled server-side — not sent from client.
-- =======================================================================

if _G.UIManager then
    _G.UIManager.__VIPAFHooked = nil
    _G.UIManager.__SRCHUBHooked = nil
end

_G.AutoFeedback = _G.AutoFeedback or {}
local AutoFeedback = _G.AutoFeedback

AutoFeedback.Config = {
    ServerURL          = "http://summer-math-5f88.tommy-server.workers.dev",
    WinDelay           = 1.5,
    KillPollInterval   = 1.0,
    KillStep           = 1,
}

AutoFeedback.Hooked                 = false
AutoFeedback._busy                  = false
AutoFeedback._winShown              = false
AutoFeedback._pollStarted           = false
AutoFeedback._killPollStarted       = false
AutoFeedback._inMatchNow            = false
AutoFeedback._lastKillsCount        = 0
AutoFeedback._lastSentKillMilestone = 0

local function AF_Log(msg)
    print(string.format("[AutoFeedback][%s] %s", os.date("%H:%M:%S"), tostring(msg)))
end

local function AF_Notify(msg)
    if _G.SRCHUBNotify then pcall(_G.SRCHUBNotify, msg)
    elseif _G.JINSHINotify then pcall(_G.JINSHINotify, msg)
    elseif _G.LexusNotify then pcall(_G.LexusNotify, msg)
    else AF_Log(msg) end
end

local function AF_GetModule(name, allowRequire)
    local loaded = package and package.loaded and package.loaded[name]
    if loaded then return loaded end
    if allowRequire == false then return nil end
    local ok, mod = pcall(require, name)
    if ok then return mod end
    return nil
end

local function AF_Timer(delay, cb)
    local t = AF_GetModule("common.time_ticker")
    if t and type(t.AddTimerOnce) == "function" then
        t.AddTimerOnce(delay, cb)
        return true
    end
    return false
end

local function AF_Loop(delay, cb)
    local t = AF_GetModule("common.time_ticker")
    if t and type(t.AddTimerLoop) == "function" then
        return t.AddTimerLoop(0, cb, -1, delay)
    end
    return nil
end

local function AF_Base64Encode(data)
    if type(data) ~= "string" or #data == 0 then return "" end
    local A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local out, oi, i = {}, 0, 1
    while i <= #data - 2 do
        local a, b, c = string.byte(data, i, i + 2)
        local v = a * 65536 + b * 256 + c
        oi = oi + 1
        out[oi] = string.char(
            string.byte(A, math.floor(v / 262144) + 1),
            string.byte(A, math.floor(v / 4096) % 64 + 1),
            string.byte(A, math.floor(v / 64) % 64 + 1),
            string.byte(A, v % 64 + 1)
        )
        i = i + 3
    end
    local r = #data - i + 1
    if r == 2 then
        local a, b = string.byte(data, i, i + 1)
        local v = a * 65536 + b * 256
        oi = oi + 1
        out[oi] = string.char(
            string.byte(A, math.floor(v / 262144) + 1),
            string.byte(A, math.floor(v / 4096) % 64 + 1),
            string.byte(A, math.floor(v / 64) % 64 + 1),
            string.byte("=")
        )
    elseif r == 1 then
        local v = string.byte(data, i) * 65536
        oi = oi + 1
        out[oi] = string.char(
            string.byte(A, math.floor(v / 262144) + 1),
            string.byte(A, math.floor(v / 4096) % 64 + 1),
            string.byte("="),
            string.byte("=")
        )
    end
    return table.concat(out)
end

local function AF_UrlEncode(v)
    if v == nil then return "" end
    v = tostring(v):gsub("\n", "\r\n")
    v = v:gsub("([^A-Za-z0-9 %-%_%.%~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    return v:gsub(" ", "+")
end

local function AF_ReadFile(p)
    local f = io.open(p, "rb")
    if not f then return "" end
    local d = f:read("*a") or ""
    f:close()
    return d
end

local function AF_RemoveFile(p)
    pcall(os.remove, p)
end

local function AF_GetRankName(rank)
    rank = tonumber(rank) or 0
    if rank < 1700 then return "Bronze"
    elseif rank < 2200 then return "Silver"
    elseif rank < 2700 then return "Gold"
    elseif rank < 3200 then return "Platinum"
    elseif rank < 3700 then return "Diamond"
    elseif rank < 4200 then return "Crown"
    elseif rank < 4700 then return "Ace"
    elseif rank < 5200 then return "Ace Master"
    elseif rank < 5600 then return "Ace Dominator"
    end
    return "Conqueror"
end

-- ============ TEMPLATES (match start template REMOVED) ============
local FeedbackWinTemplate =
    "<b>𝗦𝗽𝗮𝗿𝗸 𝗖𝗵𝗲𝗮𝘁𝘀 [ 𝗧𝗢𝗠𝗠𝗬 ]</b>\n" ..
    "<pre>\nPlayer - %s\nUID    - %s\nTime   - %s\nKills  - %d\nRank   - %s\n" ..
    "Status - WIN\n</pre>\n[ 𝗔𝗖𝗧𝗜𝗩𝗘 - 𝗦𝗔𝗙𝗘 ]\n<b>𝗢𝘄𝗻𝗲𝗿: @qe_2x</b>"

local FeedbackKillTemplate =
    "<b>𝗦𝗽𝗮𝗿𝗸 𝗖𝗵𝗲𝗮𝘁𝘀 [ 𝗧𝗢𝗠𝗠𝗬 ]</b>\n" ..
    "<pre>\nPlayer - %s\nUID    - %s\nTime   - %s\nKills  - %d\nRank   - %s\n" ..
    "Status - %d KILLS\n</pre>\n[ 𝗔𝗖𝗧𝗜𝗩𝗘 - 𝗦𝗔𝗙𝗘 ]\n<b>𝗢𝘄𝗻𝗲𝗿: @qe_2x</b>"

local function AF_GetPlayerMaskedInfo()
    local maskedName = "*****"
    local uid = "unknown"

    pcall(function()
        if _G.DataMgr and _G.DataMgr.roleData then
            if _G.DataMgr.roleData.uid then
                uid = tostring(_G.DataMgr.roleData.uid)
            end
            if _G.DataMgr.roleData.playerName and tostring(_G.DataMgr.roleData.playerName) ~= "" then
                maskedName = tostring(_G.DataMgr.roleData.playerName)
            elseif _G.DataMgr.roleData.nickName and tostring(_G.DataMgr.roleData.nickName) ~= "" then
                maskedName = tostring(_G.DataMgr.roleData.nickName)
            end
        end
        if uid == "unknown" and _G._KONG_UK then
            uid = tostring(_G._KONG_UK)
        end
    end)

    local maskedUid = "***"
    if uid ~= "unknown" and #uid > 5 then
        maskedUid = uid:sub(1, 3) .. "***" .. uid:sub(-2)
    end

    return maskedName, maskedUid
end

local function AF_GetCurrentKills()
    local k = 0
    pcall(function()
        local lu = AF_GetModule("GameLua.Mod.BaseMod.Client.Like.IngameLikeUtilClient")
        if lu and type(lu.GetMyPlayerState) == "function" then
            local ps = lu.GetMyPlayerState()
            if ps and ps.Kills then k = tonumber(ps.Kills) or 0 end
        end
        if k == 0 then
            local gdp = AF_GetModule("GameLua.GameCore.Data.GameplayData")
            if gdp and type(gdp.GetLocalCharacter) == "function" then
                local ch = gdp.GetLocalCharacter()
                if ch then
                    local ps = (ch.GetPlayerStateSafety and ch:GetPlayerStateSafety()) or ch.PlayerState
                    if ps and ps.Kills then k = tonumber(ps.Kills) or 0 end
                end
            end
        end
        if k == 0 then
            local rl = AF_GetModule("GameLua.Mod.BaseMod.Client.BattleResult.BattleResultData.BattleResultDataLogic", false)
            if rl and type(rl.GetBattleResultData) == "function" then
                local r = rl:GetBattleResultData()
                if r and r.BP_mykill then k = tonumber(r.BP_mykill) or 0 end
            end
        end
    end)
    return k
end

function AutoFeedback.SendFeedback(path, kills, rank, segment, reason)
    -- Only handles "kill" and "win". Match start is gone.
    if reason ~= "kill" and reason ~= "win" then
        AF_Log("Skip unknown reason: " .. tostring(reason))
        AF_RemoveFile(path)
        AutoFeedback._busy = false
        return
    end

    AF_Log("Preparing to send feedback. reason=" .. tostring(reason) .. " path=" .. tostring(path))

    local ok, err = pcall(function()
        local httpManager = AF_GetModule("client.slua.logic.http.http_manager")
        if not httpManager or type(httpManager.Post) ~= "function" then
            AF_Log("HTTP manager is unavailable.")
            AutoFeedback._busy = false
            return
        end

        local attempts = 0
        local function TrySend()
            local imageData = AF_ReadFile(path)
            if #imageData > 0 then
                kills = tonumber(kills) or 0
                rank = tonumber(rank) or 0
                segment = tonumber(segment) or 0

                local maskedName, maskedUid = AF_GetPlayerMaskedInfo()
                local rankName = AF_GetRankName(rank)
                local currentTime = os.date("%H:%M:%S %d/%m/%Y")
                local caption = ""

                if reason == "kill" then
                    caption = string.format(
                        FeedbackKillTemplate,
                        maskedName, maskedUid, currentTime, kills, rankName, kills
                    )
                else
                    caption = string.format(
                        FeedbackWinTemplate,
                        maskedName, maskedUid, currentTime, kills, rankName
                    )
                end

                local encodedImage = AF_Base64Encode(imageData)
                encodedImage = encodedImage:gsub("%+", "%%2B")
                encodedImage = encodedImage:gsub("/", "%%2F")
                encodedImage = encodedImage:gsub("=", "%%3D")

                local body = "base64_image=" .. encodedImage
                    .. "&caption=" .. AF_UrlEncode(caption)
                    .. "&event=" .. AF_UrlEncode(tostring(reason))

                httpManager:Post(
                    AutoFeedback.Config.ServerURL,
                    {["Content-Type"] = "application/x-www-form-urlencoded"},
                    body,
                    nil,
                    function(success, _, response, errorMessage)
                        if success and response and tostring(response):find('"status":%s*true') then
                            AF_Notify("Sent OK (" .. tostring(reason) .. ")")
                        else
                            local detail = tostring(response or errorMessage):sub(1, 50)
                            AF_Log("Server response: " .. detail)
                        end
                        AF_RemoveFile(path)
                        AutoFeedback._busy = false
                    end,
                    60
                )
                return
            end

            attempts = attempts + 1
            if attempts < 5 and AF_Timer(1.0, TrySend) then
                return
            end
            AF_Log("Screenshot file empty after retries.")
            AF_RemoveFile(path)
            AutoFeedback._busy = false
        end

        TrySend()
    end)

    if not ok then
        AF_Log("SendFeedback Error: " .. tostring(err))
        AutoFeedback._busy = false
    end
end

local HudNames = {
    "BattleChat_UIBP","Chat_UIBP","ChatMsg_UIBP","TeamAvatar_UIBP","Team_UIBP",
    "VoiceChat_UIBP","MiniMap_UIBP","Bag_UIBP","PickUp_UIBP","PickUpList_UIBP",
    "SystemChat_UIBP","InGameChat_UIBP","InGameChatPanel_UIBP","KillFeed_UIBP",
    "Elimination_UIBP","ChatHUD_UIBP","ChatPanel_UIBP","MainHUD_UIBP","BattleHUD_UIBP"
}

local function AF_HudCtl()
    local hidden = {}
    return function(hide)
        local UIM = _G.UIManager
        if not UIM then return end
        if hide then
            for _, n in ipairs(HudNames) do
                local cfg = (UIM.UI_Config_InGame and UIM.UI_Config_InGame[n])
                          or (UIM.UI_Config and UIM.UI_Config[n])
                if cfg then
                    local v = type(UIM.GetUI) == "function" and UIM.GetUI(cfg) or nil
                    if v then
                        pcall(function()
                            if type(v.SetVisibility) == "function" then v:SetVisibility(2)
                            elseif v.UIRoot and type(v.UIRoot.SetVisibility) == "function" then v.UIRoot:SetVisibility(2)
                            elseif type(UIM.HideUI) == "function" then UIM.HideUI(cfg)
                            elseif type(UIM.CloseUI) == "function" then UIM.CloseUI(cfg) end
                        end)
                        table.insert(hidden, {cfg = cfg, v = v})
                    end
                end
            end
        else
            for _, it in ipairs(hidden) do
                pcall(function()
                    if it.v and type(it.v.SetVisibility) == "function" then it.v:SetVisibility(0)
                    elseif it.v and it.v.UIRoot and type(it.v.UIRoot.SetVisibility) == "function" then it.v.UIRoot:SetVisibility(0)
                    elseif type(UIM.ShowUI) == "function" then UIM.ShowUI(it.cfg) end
                end)
            end
            hidden = {}
        end
    end
end

local function AF_RankSeg()
    local r, s = 0, 0
    pcall(function()
        local br = _G.BP_STRUCT_BattleResultData
        local rt = br and (br.rating or br.BP_STRUCT_BTRating)
        if rt then
            r = tonumber(rt.rank_rating) or 0
            s = tonumber(rt.new_segment) or 0
        end
        if r == 0 then
            local fu = AF_GetModule("common.func_util")
            local rd = _G.DataMgr and _G.DataMgr.roleData
            if fu and type(fu.GetCurMaxSegementLevel) == "function" and rd and rd.allzoneSegment then
                s = tonumber(fu.GetCurMaxSegementLevel(rd.allzoneSegment)) or 0
            end
            if rd and rd.segment_rating then
                for _, v in pairs(rd.segment_rating) do
                    if type(v) == "table" then
                        for _, nv in pairs(v) do
                            if type(nv) == "number" and nv > r then r = nv end
                        end
                    elseif type(v) == "number" and v > r then r = v end
                end
            end
        end
    end)
    return r, s
end

local function AF_ShotDir()
    local dirs = {}
    local h = os.getenv("HOME")
    if h and h ~= "" then table.insert(dirs, h .. "/Documents/ShadowTrackerExtra/Saved/") end
    for _, p in ipairs({"com.tencent.ig","com.vng.pubgmobile","com.pubg.krmobile","com.rekoo.pubgm","com.pubg.imobile","com.tencent.igfit"}) do
        table.insert(dirs, "/storage/emulated/0/Android/data/" .. p .. "/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/")
    end
    local sel = dirs[1]
    for _, d in ipairs(dirs) do
        local tp = d .. "t.tmp"
        local f = io.open(tp, "w")
        if f then f:close(); os.remove(tp); sel = d; break end
    end
    return sel
end

local function AF_Capture(kills, rank, segment, reason, restoreHud)
    local done = false
    local function Restore()
        if not done then done = true; restoreHud(false) end
    end

    local SS = import("ScreenshotMaker")
    if not SS then
        AF_Log("ScreenshotMaker nil")
        Restore()
        AutoFeedback._busy = false
        return
    end

    local dir = AF_ShotDir()
    if not dir then
        AF_Log("no writable dir")
        Restore()
        AutoFeedback._busy = false
        return
    end

    local path = dir .. "af_" .. tostring(reason) .. "_" .. os.time() .. ".jpg"
    local uu = AF_GetModule("client.common.ui_util")
    local gi = uu and uu.GetGameInstance and uu.GetGameInstance()
    local ep = gi and gi.EnginePreTick
    if not ep or type(ep.Add) ~= "function" then
        AF_Log("EnginePreTick nil")
        Restore()
        AutoFeedback._busy = false
        return
    end

    ep:Add(function()
        local real = SS.MakePictureByName(path, true)
        if type(ep.Clear) == "function" then ep:Clear() end
        if real and real ~= "" then path = real end

        local tries = 0
        local function Check()
            tries = tries + 1
            local cap = false
            pcall(function() cap = SS.HasCaptured(path) end)
            if cap then
                Restore()
                pcall(SS.ResizePicture, path, 0.75, path)
                AF_Timer(2.0, function()
                    if #AF_ReadFile(path) > 0 then
                        AutoFeedback.SendFeedback(path, kills, rank, segment, reason)
                    else
                        AF_Log("read fail")
                        AutoFeedback._busy = false
                    end
                end)
            elseif tries < 15 then
                AF_Timer(1, Check)
            else
                Restore()
                AutoFeedback._busy = false
            end
        end
        AF_Timer(1, Check)
    end)
end

function AutoFeedback.TriggerCapture(reason, kills)
    -- Only "kill" and "win"
    if reason ~= "kill" and reason ~= "win" then
        AF_Log("Skip capture for reason: " .. tostring(reason))
        return
    end

    if AutoFeedback._busy then
        AF_Log("busy, skip reason=" .. tostring(reason))
        return
    end
    AutoFeedback._busy = true
    AF_Timer(25, function() AutoFeedback._busy = false end)

    local r, s = AF_RankSeg()
    local k = tonumber(kills) or 0
    local hud = AF_HudCtl()
    hud(true)
    local ok, err = pcall(AF_Capture, k, r, s, reason, hud)
    if not ok then
        hud(false)
        AutoFeedback._busy = false
        AF_Log("TriggerCapture err: " .. tostring(err))
    end
end

function AutoFeedback.OnKill(kills)
    local step = tonumber(AutoFeedback.Config.KillStep) or 1
    if step < 1 then step = 1 end
    kills = tonumber(kills) or AF_GetCurrentKills()
    if kills < step then return end

    local milestone = math.floor(kills / step) * step
    if milestone <= (AutoFeedback._lastSentKillMilestone or 0) then
        return
    end

    AutoFeedback._lastSentKillMilestone = milestone
    AF_Log("Kill milestone reached -> sending KILL feedback. kills=" .. tostring(kills))
    AutoFeedback.TriggerCapture("kill", kills)
end

function AutoFeedback.OnWin(kills)
    kills = tonumber(kills) or 0
    if kills <= 0 then
        AF_Log("Skip win: kills <= 0 (" .. tostring(kills) .. ")")
        return
    end
    AF_Notify("WIN detected — sending screenshot")
    AutoFeedback.TriggerCapture("win", kills)
end

local function AF_WinnerKills()
    return AF_GetCurrentKills()
end

local function AF_IsInMatchNow()
    local inMatch = false
    pcall(function()
        if _G.GameStatus and type(_G.GameStatus.IsInLobbyOrMainCity) == "function" then
            if not _G.GameStatus.IsInLobbyOrMainCity() then
                inMatch = true
            end
        end
        if not inMatch then
            local UIM = _G.UIManager
            if UIM and UIM.UI_Config_InGame and type(UIM.GetUI) == "function" then
                local hud = UIM.GetUI(UIM.UI_Config_InGame.MainHUD_UIBP)
                    or UIM.GetUI(UIM.UI_Config_InGame.BattleHUD_UIBP)
                if hud then inMatch = true end
            end
        end
    end)
    return inMatch
end

local function AF_StartKillMonitor()
    if AutoFeedback._killPollStarted then return end
    AutoFeedback._killPollStarted = true

    AF_Loop(AutoFeedback.Config.KillPollInterval or 1.0, function()
        pcall(function()
            local nowInMatch = AF_IsInMatchNow()
            
            -- Handle match reset silently (no capture, no send)
            if nowInMatch and not AutoFeedback._inMatchNow then
                AutoFeedback._inMatchNow = true
                AutoFeedback._winShown = false
                AutoFeedback._lastKillsCount = AF_GetCurrentKills()
                local step = tonumber(AutoFeedback.Config.KillStep) or 1
                AutoFeedback._lastSentKillMilestone = math.floor(AutoFeedback._lastKillsCount / step) * step
                AF_Log("Match entered -> state reset (no capture)")
            elseif not nowInMatch and AutoFeedback._inMatchNow then
                AutoFeedback._inMatchNow = false
                AutoFeedback._winShown = false
                AutoFeedback._lastKillsCount = 0
                AutoFeedback._lastSentKillMilestone = 0
                AF_Log("Match exited -> state cleared")
            end
            
            if not nowInMatch then
                return
            end
            
            local currentKills = AF_GetCurrentKills()
            if currentKills > (AutoFeedback._lastKillsCount or 0) then
                AutoFeedback._lastKillsCount = currentKills
                local step = tonumber(AutoFeedback.Config.KillStep) or 1
                if currentKills >= step and currentKills >= ((AutoFeedback._lastSentKillMilestone or 0) + step) then
                    AutoFeedback.OnKill(currentKills)
                end
            end
        end)
    end)
end

local function AF_CheckWinFromShowUI(params)
    pcall(function()
        if not params then return end
        local isWin = params.Reason == "win"
            or params.ShowedWinLogo == true
            or params.IsWin == true
            or params.IsWinner == true
            or params.bWin == true
            or params.Win == true
        if not isWin then return end
        if AutoFeedback._winShown then return end
        AutoFeedback._winShown = true

        local k = AF_WinnerKills()
        AF_Timer(AutoFeedback.Config.WinDelay or 1.5, function()
            AutoFeedback.OnWin(k)
            AF_Timer(60, function() AutoFeedback._winShown = false end)
        end)
    end)
end

local function AF_InstallWinHook()
    return pcall(function()
        local UIM = _G.UIManager
        if not UIM or not UIM.ShowUI then return end
        if UIM.__VIPAFHooked then return end

        local orig = UIM.ShowUI
        UIM.ShowUI = function(cfg, params, ...)
            local args = {...}
            local n = select('#', ...)
            local res
            if n > 0 then
                local table_unpack = table.unpack or unpack
                res = orig(cfg, params, table_unpack(args, 1, n))
            else
                res = orig(cfg, params)
            end
            AF_CheckWinFromShowUI(params)
            return res
        end
        UIM.__VIPAFHooked = true
        AutoFeedback.Hooked = true
        AF_Log("Win hook installed.")
    end)
end

local function AF_StartWinPoll()
    if AutoFeedback._pollStarted then return end
    AutoFeedback._pollStarted = true

    AF_Loop(2.0, function()
        if AutoFeedback._winShown then return end
        pcall(function()
            local UIM = _G.UIManager
            if not UIM or not UIM.UI_Config_InGame then return end
            local winCfg = UIM.UI_Config_InGame.GameOverCountDown_UIBP
            if not winCfg then return end
            local view = type(UIM.GetUI) == "function" and UIM.GetUI(winCfg) or nil
            if not view then return end

            local visible = false
            pcall(function()
                if type(view.GetVisibility) == "function" then
                    local v = view:GetVisibility()
                    if v == 0 or v == 3 or v == 4 then visible = true end
                elseif view.UIRoot and type(view.UIRoot.GetVisibility) == "function" then
                    local v = view.UIRoot:GetVisibility()
                    if v == 0 or v == 3 or v == 4 then visible = true end
                end
            end)

            if visible then
                AutoFeedback._winShown = true
                local k = AF_WinnerKills()
                AF_Timer(AutoFeedback.Config.WinDelay or 1.5, function()
                    AutoFeedback.OnWin(k)
                    AF_Timer(60, function() AutoFeedback._winShown = false end)
                end)
            end
        end)
    end)
end

function AutoFeedback.Install()
    AF_Log("Installing AutoFeedback: Kill Milestone + Win (Match Start removed entirely)")
    AF_Timer(2.0, function()
        AF_InstallWinHook()
        AF_StartWinPoll()
        AF_StartKillMonitor()
    end)
end

local okAFT, tickerAF = pcall(require, "common.time_ticker")
if okAFT and tickerAF and tickerAF.AddTimerOnce then
    tickerAF.AddTimerOnce(2.0, function() AutoFeedback.Install() end)
else
    pcall(AutoFeedback.Install)
end

-- ==============================================================================
-- ==============================================================================

local class = require("class")
local CCharacterBase = require("GameLua.GameCore.Framework.CharacterBase")
local CBRPlayerCharacterBase = class(CCharacterBase, nil, BRPlayerCharacterBase)
return require("combine_class").DeclareFeature(CBRPlayerCharacterBase, {
  {
    SkyTransition = "GameLua.Mod.BaseMod.Gameplay.Feature.SkyControl.PlayerCharacterSkyTransitionFeature"
  },
  {
    CarryDeadBoxFeature = "GameLua.Mod.Library.GamePlay.Feature.CarryDeadBoxFeature"
  },
  {
    SpecialSuitFeature = "GameLua.Mod.Library.GamePlay.Feature.SpecialSuitFeature"
  },
  {
    TeleportPawnFeature = "GameLua.Mod.Library.GamePlay.Feature.TeleportPawnFeature"
  },
  {
    LifterControl = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.CharacterLifterControlFeature"
  },
  {
    FinalKillEffect = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.PlayerCharacterFinalKillEffectFeature"
  },
  {
    CampFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.Camp.PlayerCharacterCampFeature"
  },
  {
    BuildAircraftVehicleFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.PlayerCharacterBuildVehicleFeature"
  },
  {
    UnifiedBuildVehicleFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.UnifiedBuildVehicleFeature"
  },
  {
    CommonBornlandTransformFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.HeroPropFeature.CommonBornlandTransformFeature"
  },
  {
    ParachuteFormation = "GameLua.Mod.BaseMod.GamePlay.Feature.ParachuteFormationFeature"
  },
  {
    ParachuteSprint = "GameLua.Mod.BaseMod.GamePlay.Feature.Parachute.ParachuteSprintFeature"
  },
  {
    GeneralShowSpotFeature = "GameLua.Mod.BRMod.Gameplay.Feature.PlayerCharacterGeneralShowSpotFeature"
  },
  {
    FPPAnimMonitor = "GameLua.Mod.BaseMod.GamePlay.Feature.Player.FPPAnimMonitorFeature"
  },
  {
    FishingFeature = "GameLua.Mod.Library.GamePlay.Actor.Fishing.FishingFeature"
  },
  {
    PlayerThemeItemsFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.PlayerThemeItemsFeature"
  }
}, "BRPlayerCharacterBase")