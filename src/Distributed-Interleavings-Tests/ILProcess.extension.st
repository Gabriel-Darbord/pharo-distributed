Extension { #name : 'ILProcess' }

{ #category : '*Distributed-Interleavings-Tests' }
ILProcess >> isTurningAt: aContext [
	"The method of Interleavings at the commit that the baseline names, with one correction: there, stands is nil in a process that has only read what was known when it began. Remove me when the baseline names a commit with this correction."

	| stand |
	rereads <= 3 ifTrue: [ ^ false ].
	rereads > 30 ifTrue: [ ^ true ].
	stands ifNil: [ stands := Set new ].
	stand := self standAt: aContext.
	(stands includes: stand) ifTrue: [ ^ true ].
	stands add: stand.
	^ false
]
