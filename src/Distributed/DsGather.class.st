"
I am the output of the tasks whose elements go to the image that asks: all of them, or the first ones up to a limit.
"
Class {
	#name : 'DsGather',
	#superclass : 'DsOutput',
	#instVars : [
		'limit'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'accessing' }
DsGather >> label [

	^ limit ifNil: [ 'send the elements' ] ifNotNil: [ 'send the first ' , limit printString ]
]

{ #category : 'accessing' }
DsGather >> limit [

	^ limit
]

{ #category : 'accessing' }
DsGather >> limit: anInteger [
	"How many elements a task sends at most, or nil for all."

	limit := anInteger
]

{ #category : 'testing' }
DsGather >> needsAll [

	^ limit isNil
]

{ #category : 'accessing' }
DsGather >> targetClass [

	^ DsGatherTarget
]
