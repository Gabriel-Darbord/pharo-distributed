Extension { #name : 'BlockClosure' }

{ #category : '*Distributed' }
BlockClosure >> distributedFunction [
	"Signal DsNotSendable when a worker could not run me."

	^ (DsBlockCheck on: self) checked
]

{ #category : '*Distributed' }
BlockClosure >> distributedLabel [

	^ DsBlockCheck textOf: self
]
