"
I keep the elements, for DsGather.
"
Class {
	#name : 'DsGatherTarget',
	#superclass : 'DsTarget',
	#instVars : [
		'elements'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'accessing' }
DsGatherTarget >> adder [

	^ output limit ifNil: [ [ :each | elements addLast: each ] ] ifNotNil: [ :limit |
			  [ :each |
				  elements addLast: each.
				  elements size >= limit ifTrue: [ run stop ] ] ]
]

{ #category : 'operations' }
DsGatherTarget >> finish [

	run counters rowsWritten: elements size.
	^ elements asArray
]

{ #category : 'operations' }
DsGatherTarget >> open [

	elements := OrderedCollection new
]
